import { fireEvent, render, screen } from "@testing-library/react";
import { afterEach, beforeEach, expect, test, vi } from "vitest";
import DateRangeField from "./date-range-field";

beforeEach(() => vi.useFakeTimers());
afterEach(() => vi.useRealTimers());

test("waits for a full year before filtering on a typed date", () => {
  const onChange = vi.fn();
  render(<DateRangeField value={{}} onChange={onChange} />);
  const from = screen.getByLabelText("From date");

  // What Chromium reports while the year is typed one digit at a time.
  for (const partial of ["0002-01-11", "0020-01-11", "0202-01-11"]) {
    fireEvent.change(from, { target: { value: partial } });
  }
  vi.advanceTimersByTime(400);
  expect(onChange).not.toHaveBeenCalled();
  expect(from).toHaveValue("0202-01-11");

  fireEvent.change(from, { target: { value: "2026-01-11" } });
  vi.advanceTimersByTime(400);
  expect(onChange).toHaveBeenCalledExactlyOnceWith({ from: "2026-01-11", to: undefined });
});

test("only filters on the date typing settles on, not the ones it passes through", () => {
  const onChange = vi.fn();
  render(<DateRangeField value={{ from: "2026-11-30", to: "2026-11-30" }} onChange={onChange} />);
  const from = screen.getByLabelText("From date");

  // Retyping the day over an existing date: "1" makes the 1st, "5" the 15th.
  fireEvent.change(from, { target: { value: "2026-11-01" } });
  vi.advanceTimersByTime(150);
  fireEvent.change(from, { target: { value: "2026-11-15" } });
  vi.advanceTimersByTime(400);

  expect(onChange).toHaveBeenCalledExactlyOnceWith({ from: "2026-11-15", to: "2026-11-30" });
});

test("does not filter on a date past the latest allowed day", () => {
  const onChange = vi.fn();
  render(<DateRangeField value={{}} onChange={onChange} max="2026-11-30" />);

  fireEvent.change(screen.getByLabelText("From date"), { target: { value: "9202-02-11" } });
  vi.advanceTimersByTime(400);

  expect(onChange).not.toHaveBeenCalled();
});

test("keeps focus in the date group after clearing the dates", () => {
  const onChange = vi.fn();
  render(<DateRangeField value={{ from: "2026-11-01", to: "2026-11-30" }} onChange={onChange} />);

  fireEvent.click(screen.getByRole("button", { name: "Clear dates" }));

  expect(onChange).toHaveBeenCalledWith({});
  expect(screen.getByLabelText("From date")).toHaveFocus();
});
