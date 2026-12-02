"use client";

import { ChevronDown, LoaderCircle } from "lucide-react";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { useEffect, useRef, useState, type FormEvent, type ReactNode } from "react";
import DiscardChangesDialog from "@/src/components/ui/molecules/discard-changes-dialog";
import { Button, buttonVariants } from "@/components/ui/button";
import { Input } from "@/src/components/ui/atoms/input";
import Textarea from "@/src/components/ui/atoms/textarea";
import BrandSelect from "@/src/components/ui/molecules/brand-select";
import FormField, { fieldMessageId } from "@/src/features/brands/components/molecules/form-field";
import type { MenuBrand } from "@/src/features/menu/utils/menu";
import { useUnits } from "../../hooks/useUnits";
import {
  countProblems,
  firstProblemId,
  moveItem,
  newIngredientDraft,
  newStepDraft,
  RECIPE_LIMITS,
  recipeFieldId,
  suggestRecipeCode,
  validateRecipeForm,
  type IngredientDraft,
  type RecipeFormErrors,
  type RecipeFormValues,
} from "../../utils/recipe-form";
import type { RecipeSaveError } from "../../utils/recipe-errors";
import { groupUnits, type Unit } from "../../utils/units";
import ConfidentialTag from "../atoms/confidential-tag";
import RecipePanel from "../atoms/recipe-panel";
import IngredientEditor from "../molecules/ingredient-editor";
import StepEditor from "../molecules/step-editor";
import AddUnitModal from "./add-unit-modal";

// DESIGN.md › Elevation: floating surfaces get Shadow 3; dark mode swaps it for a hairline edge.
const FLOATING =
  "shadow-[0_8px_24px_rgba(25,41,62,0.14),0_2px_8px_rgba(25,41,62,0.08)] dark:shadow-none dark:ring-1 dark:ring-hairline";

const count = (n: number, one: string, many: string) => `${n} ${n === 1 ? one : many}`;

type RecipeFormProps = {
  /** Above the panels: back link, title and what saving does. */
  header: ReactNode;
  initialValues: RecipeFormValues;
  /** A new recipe's code follows its brand and name until someone types their own. */
  suggestCode: boolean;
  /** The brands a new recipe can go to. */
  brands: MenuBrand[];
  /** When editing: the API doesn't let a recipe move to another brand. */
  lockedBrand?: MenuBrand;
  submitLabel: string;
  /** Finishes "Fix 2 problems to …", e.g. "add this recipe". */
  savePhrase: string;
  cancelHref: string;
  /**
   * Called with values that pass validation. Resolves to nothing once saved, or
   * to what stopped it, which the form shows beside the field or the save button.
   */
  onSave: (values: RecipeFormValues) => Promise<RecipeSaveError | undefined>;
};

// Laid out like the recipe page: details on top, ingredients beside steps,
// the confidential notes last. Shared by the add and edit pages.
export default function RecipeForm({
  header,
  initialValues,
  suggestCode,
  brands,
  lockedBrand,
  submitLabel,
  savePhrase,
  cancelHref,
  onSave,
}: RecipeFormProps) {
  const [values, setValues] = useState<RecipeFormValues>(initialValues);
  const [codeEdited, setCodeEdited] = useState(!suggestCode);
  // Errors show after the first save attempt, then follow every keystroke.
  const [submitted, setSubmitted] = useState(false);
  const [announcement, setAnnouncement] = useState("");
  // What stopped the last save, shown until the form changes.
  const [notice, setNotice] = useState<{ error: RecipeSaveError; values: RecipeFormValues } | null>(null);
  const [saving, setSaving] = useState(false);
  // Codes the API said another recipe already has; the Code field flags them from then on.
  const [takenCodes, setTakenCodes] = useState<Set<string>>(() => new Set());

  // A row added or moved by a button gets focus once it has rendered.
  const focusAfterRender = useRef<string | null>(null);
  useEffect(() => {
    if (!focusAfterRender.current) return;
    document.getElementById(focusAfterRender.current)?.focus();
    focusAfterRender.current = null;
  });

  // Units come from the API (GET /units); one added here (POST /units) joins the list.
  const units = useUnits();
  const unitCodes = new Set(units.units.map((unit) => unit.code));
  const unitGroups = groupUnits(units.units);
  // The ingredient row whose unit picker opened the add-unit dialog.
  const [addingUnitFor, setAddingUnitFor] = useState<string | null>(null);
  const addingUnitRow = values.ingredients.find((row) => row.key === addingUnitFor);

  const errors: RecipeFormErrors = submitted ? validateRecipeForm(values, takenCodes, unitCodes) : {};
  const problems = countProblems(errors);

  // Unsaved work is guarded: the browser asks on reload or close, Cancel asks here.
  const router = useRouter();
  const [initial] = useState(() => JSON.stringify(initialValues));
  const dirty = JSON.stringify(values) !== initial;
  const [confirmingDiscard, setConfirmingDiscard] = useState(false);
  useEffect(() => {
    if (!dirty || saving) return;
    const warn = (e: BeforeUnloadEvent) => e.preventDefault();
    window.addEventListener("beforeunload", warn);
    return () => window.removeEventListener("beforeunload", warn);
  }, [dirty, saving]);

  // Confidential notes stay folded away until someone wants them, or they already say something.
  const [notesOpen, setNotesOpen] = useState(() => initialValues.notes.trim() !== "");

  const unitAdded = (unit: Unit) => {
    units.add(unit);
    if (addingUnitFor) changeIngredient(addingUnitFor, { unit: unit.code });
    setAddingUnitFor(null);
  };

  const setDetail = (key: "brand" | "name" | "code" | "notes", value: string) =>
    setValues((current) => {
      const next = { ...current, [key]: value };
      if ((key === "brand" || key === "name") && !codeEdited) next.code = suggestRecipeCode(next.brand, next.name);
      return next;
    });

  const changeCode = (value: string) => {
    // Clearing a suggested code hands it back to the suggestion on the next brand or name change.
    if (suggestCode) setCodeEdited(value !== "");
    setValues((current) => ({ ...current, code: value }));
  };

  const changeIngredient = (key: string, patch: Partial<IngredientDraft>) =>
    setValues((current) => ({
      ...current,
      ingredients: current.ingredients.map((row) => (row.key === key ? { ...row, ...patch } : row)),
    }));

  const addIngredient = () => {
    // A new row keeps the unit of the row above, since runs of grams or millilitres are common.
    const row = newIngredientDraft(values.ingredients.at(-1)?.unit);
    focusAfterRender.current = recipeFieldId.ingredient(row.key, "quantity");
    setValues((current) => ({ ...current, ingredients: [...current.ingredients, row] }));
  };

  const removeIngredient = (key: string) => {
    const index = values.ingredients.findIndex((row) => row.key === key);
    const rest = values.ingredients.filter((row) => row.key !== key);
    // Removing the only row leaves a blank one rather than an empty panel.
    const next = rest.length > 0 ? rest : [newIngredientDraft()];
    const neighbour = next[Math.min(index, next.length - 1)];
    focusAfterRender.current = recipeFieldId.ingredient(neighbour.key, "quantity");
    setValues((current) => ({ ...current, ingredients: next }));
  };

  const addStep = () => {
    const step = newStepDraft();
    focusAfterRender.current = recipeFieldId.step(step.key);
    setValues((current) => ({ ...current, steps: [...current.steps, step] }));
  };

  const removeStep = (key: string) => {
    const index = values.steps.findIndex((s) => s.key === key);
    const rest = values.steps.filter((s) => s.key !== key);
    const next = rest.length > 0 ? rest : [newStepDraft()];
    focusAfterRender.current = recipeFieldId.step(next[Math.min(index, next.length - 1)].key);
    setValues((current) => ({ ...current, steps: next }));
    setAnnouncement(`Step ${index + 1} removed.`);
  };

  const moveStep = (key: string, delta: -1 | 1) => {
    const index = values.steps.findIndex((s) => s.key === key);
    const target = index + delta;
    const next = moveItem(values.steps, index, delta);
    if (next === values.steps) return;
    // Keep focus on the arrow that was pressed, or its partner once the step reaches an end.
    const atEnd = target === 0 || target === next.length - 1;
    const direction = delta < 0 ? "up" : "down";
    const other = delta < 0 ? "down" : "up";
    focusAfterRender.current = `${key}-${atEnd ? other : direction}`;
    setValues((current) => ({ ...current, steps: next }));
    setAnnouncement(`Step ${index + 1} is now step ${target + 1}.`);
  };

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    if (saving) return;
    setSubmitted(true);
    const found = validateRecipeForm(values, takenCodes, unitCodes);
    if (countProblems(found) > 0) {
      const id = firstProblemId(values, found);
      if (id) document.getElementById(id)?.focus();
      return;
    }
    setSaving(true);
    const error = await onSave(values);
    setSaving(false);
    if (error?.field === "code") {
      setTakenCodes((current) => new Set(current).add(values.code.trim().toUpperCase()));
      setNotice(null);
      focusAfterRender.current = recipeFieldId.code;
      return;
    }
    setNotice(error ? { error, values } : null);
  };

  const filledIngredients = values.ingredients.filter((row) => row.name.trim()).length;
  const filledSteps = values.steps.filter((s) => s.instruction.trim()).length;
  const codeHint = codeEdited ? "Must be unique across all recipes." : "Suggested from the brand and name.";
  const showNotice = notice !== null && notice.values === values;
  const showNotes = notesOpen || Boolean(errors.notes);

  return (
    <form noValidate onSubmit={submit} className="motion-safe:animate-page-in">
      {header}

      <div className="mt-6 grid gap-4">
        <RecipePanel id="recipe-form-details-heading" title="Details">
          {/* The code is a short identifier, so it gets a short field; the name takes the room. */}
          <div className="grid gap-5 py-4 md:grid-cols-[minmax(0,14rem)_minmax(0,1fr)_minmax(0,17rem)] md:gap-4">
            {lockedBrand ? (
              <FormField id={recipeFieldId.brand} label="Brand" hint="A recipe stays with its brand.">
                <Input
                  id={recipeFieldId.brand}
                  readOnly
                  value={lockedBrand.name}
                  aria-describedby={fieldMessageId(recipeFieldId.brand, true)}
                  className="h-10 bg-surface-hover text-ink-muted md:text-sm"
                />
              </FormField>
            ) : (
              <FormField id={recipeFieldId.brand} label="Brand" error={errors.brand}>
                <BrandSelect
                  id={recipeFieldId.brand}
                  brands={brands}
                  value={values.brand}
                  onChange={(code) => setDetail("brand", code)}
                  aria-invalid={Boolean(errors.brand)}
                  aria-describedby={fieldMessageId(recipeFieldId.brand, Boolean(errors.brand))}
                />
              </FormField>
            )}
            <FormField id={recipeFieldId.name} label="Name" error={errors.name}>
              <Input
                id={recipeFieldId.name}
                autoComplete="off"
                maxLength={RECIPE_LIMITS.name}
                placeholder="e.g. Kimchi Fried Rice"
                value={values.name}
                onChange={(e) => setDetail("name", e.target.value)}
                aria-invalid={Boolean(errors.name)}
                aria-describedby={fieldMessageId(recipeFieldId.name, Boolean(errors.name))}
              />
            </FormField>
            <FormField id={recipeFieldId.code} label="Code" hint={codeHint} error={errors.code}>
              <Input
                id={recipeFieldId.code}
                autoComplete="off"
                autoCapitalize="characters"
                spellCheck={false}
                maxLength={RECIPE_LIMITS.code}
                placeholder="RCP-"
                value={values.code}
                onChange={(e) => changeCode(e.target.value.toUpperCase())}
                aria-invalid={Boolean(errors.code)}
                aria-describedby={fieldMessageId(recipeFieldId.code, true)}
                className="font-mono text-sm tracking-[0.04em] uppercase md:text-sm"
              />
            </FormField>
          </div>
        </RecipePanel>

        <div className="grid gap-4 xl:grid-cols-2 xl:items-start">
          <RecipePanel
            id="recipe-form-ingredients-heading"
            title="Ingredients"
            aside={filledIngredients > 0 ? count(filledIngredients, "item", "items") : null}
          >
            <IngredientEditor
              ingredients={values.ingredients}
              onChange={changeIngredient}
              onAdd={addIngredient}
              onRemove={removeIngredient}
              onFocusRequest={(id) => document.getElementById(id)?.focus()}
              errors={errors}
              unitGroups={unitGroups}
              onAddUnit={setAddingUnitFor}
            />
          </RecipePanel>

          <RecipePanel
            id="recipe-form-steps-heading"
            title="Steps"
            aside={filledSteps > 0 ? count(filledSteps, "step", "steps") : null}
          >
            <StepEditor
              steps={values.steps}
              onChange={(key, instruction) =>
                setValues((current) => ({
                  ...current,
                  steps: current.steps.map((s) => (s.key === key ? { ...s, instruction } : s)),
                }))
              }
              onAdd={addStep}
              onRemove={removeStep}
              onMove={moveStep}
              errors={errors}
              announcement={announcement}
            />
          </RecipePanel>
        </div>

        {/* Optional and confidential: one line until it's wanted, full width once open. */}
        <section aria-labelledby="recipe-form-notes-heading" className="rounded-xl border border-hairline bg-card">
          <h2 id="recipe-form-notes-heading">
            <button
              type="button"
              aria-expanded={showNotes}
              aria-controls="recipe-form-notes-body"
              onClick={() => setNotesOpen((open) => !open)}
              className="flex w-full cursor-pointer items-center gap-3 rounded-xl px-4 py-3 text-left font-semibold text-ink outline-none hover:bg-surface-hover/50 focus-visible:ring-2 focus-visible:ring-ring md:px-5"
            >
              Formulation notes
              <span className="text-sm font-normal text-ink-muted">Optional</span>
              <span className="ml-auto flex items-center gap-3">
                <ConfidentialTag />
                <ChevronDown
                  aria-hidden="true"
                  className={`size-4 text-ink-muted transition-transform motion-reduce:transition-none ${showNotes ? "rotate-180" : ""}`}
                />
              </span>
            </button>
          </h2>
          <div id="recipe-form-notes-body" hidden={!showNotes} className="border-t border-hairline px-4 py-4 md:px-5">
              <FormField
                id={recipeFieldId.notes}
                label="Notes for recipe managers"
                hint={`Yield, sourcing, what to watch for. ${values.notes.trim().length} of ${RECIPE_LIMITS.notes} characters.`}
                error={errors.notes}
              >
                <Textarea
                  id={recipeFieldId.notes}
                  rows={4}
                  maxLength={RECIPE_LIMITS.notes}
                  value={values.notes}
                  onChange={(e) => setDetail("notes", e.target.value)}
                  aria-invalid={Boolean(errors.notes)}
                  aria-describedby={fieldMessageId(recipeFieldId.notes, true)}
                />
              </FormField>
          </div>
        </section>
      </div>

      <div
        className={`sticky bottom-4 z-10 mt-6 flex flex-wrap items-center justify-between gap-x-4 gap-y-3 rounded-xl bg-card px-4 py-3 md:px-5 ${FLOATING}`}
      >
        <p aria-live="polite" className="text-sm">
          {problems > 0 ? (
            <span className="font-semibold text-danger-ink dark:text-destructive">
              Fix {count(problems, "problem", "problems")} to {savePhrase}.
            </span>
          ) : showNotice ? (
            <span
              className={
                notice.error.tone === "info"
                  ? "font-semibold text-ink"
                  : "font-semibold text-danger-ink dark:text-destructive"
              }
            >
              {notice.error.message}
            </span>
          ) : (
            <span className="text-ink-muted">Blank ingredient rows and steps are left out.</span>
          )}
        </p>
        <div className="ml-auto flex gap-2">
          <Link
            href={cancelHref}
            onClick={(e) => {
              if (!dirty) return;
              e.preventDefault();
              setConfirmingDiscard(true);
            }}
            className={buttonVariants({ variant: "outline", size: "lg", className: "h-10 px-4 font-semibold" })}
          >
            Cancel
          </Link>
          <Button type="submit" size="lg" className="h-10 px-4 font-semibold" disabled={saving} aria-busy={saving}>
            {saving ? <LoaderCircle aria-hidden="true" className="animate-spin" /> : null}
            {saving ? "Saving…" : submitLabel}
          </Button>
        </div>
      </div>

      <DiscardChangesDialog
        open={confirmingDiscard}
        onOpenChange={setConfirmingDiscard}
        onDiscard={() => {
          setConfirmingDiscard(false);
          router.push(cancelHref);
        }}
      />

      <AddUnitModal
        open={addingUnitFor !== null}
        onOpenChange={(open) => {
          if (!open) setAddingUnitFor(null);
        }}
        onCreated={unitAdded}
        existingCodes={new Set(units.units.map((unit) => unit.code.toLowerCase()))}
        defaultDimension={units.units.find((unit) => unit.code === addingUnitRow?.unit)?.dimension}
      />
    </form>
  );
}
