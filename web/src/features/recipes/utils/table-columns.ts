// Column classes shared by the recipes table header, rows and skeleton rows.
// Recipe has no width of its own, so it takes the Brand column's share when a
// single brand is picked and that column drops out. Fixed rem widths for the
// narrow columns, so extra width on wide screens goes to the recipe name.
export const COL = {
  recipe: "",
  brand: "xl:w-[16%]",
  version: "xl:w-[6.5rem]",
  updated: "xl:w-[10rem]",
  status: "xl:w-[7.5rem]",
  view: "xl:w-[8.5rem]",
};

export function columnCount(showBrand: boolean) {
  return Object.keys(COL).length - (showBrand ? 0 : 1);
}
