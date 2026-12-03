// Column classes shared by the staff table header, rows and skeleton rows.
export const CLUSTER = "md:w-px md:pr-10 xl:pr-4";

export const COL = {
  name: "xl:w-[28%]",
  username: "xl:w-[22%]",
  role: "xl:w-[20%]",
  status: "xl:w-[16%]",
  /** View, Edit and Deactivate icons. */
  view: "xl:w-[14%]",
};

export const COLUMN_COUNT = Object.keys(COL).length;
