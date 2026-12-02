"use client";

import { useRef } from "react";
import { Button } from "@/components/ui/button";
import { Dialog, DialogClose, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from "@/components/ui/dialog";

type DiscardChangesDialogProps = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  onDiscard: () => void;
};

// Asked before leaving a form with unsaved work. Focus starts on "Keep editing",
// so a reflexive Enter never throws the work away.
export default function DiscardChangesDialog({ open, onOpenChange, onDiscard }: DiscardChangesDialogProps) {
  const keepRef = useRef<HTMLButtonElement>(null);
  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent role="alertdialog" initialFocus={keepRef} showCloseButton={false} className="sm:max-w-md">
        <DialogHeader>
          <DialogTitle>Discard your changes?</DialogTitle>
          <DialogDescription>Nothing you changed on this page has been saved yet.</DialogDescription>
        </DialogHeader>
        <DialogFooter>
          <DialogClose ref={keepRef} render={<Button variant="outline" />}>
            Keep editing
          </DialogClose>
          <Button variant="destructive" onClick={onDiscard}>
            Discard changes
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
