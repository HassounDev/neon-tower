import catalogJson from "./catalog.json";

/** What one purchase of a product credits. Decided here, never by the app. */
export interface Grant {
  coins: number;
  gems: number;
  items: string[];
}

export const BUNDLE_ID: string = catalogJson.bundleId;

const products: Record<string, Grant> = catalogJson.products;

export function grantFor(productId: string): Grant | undefined {
  return Object.prototype.hasOwnProperty.call(products, productId)
    ? products[productId]
    : undefined;
}

export const productIds = (): string[] => Object.keys(products);
