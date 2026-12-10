import type { CardDTO } from "./types";

/**
 * Nome para exibição: no idioma configurado como título e, logo abaixo,
 * o nome em inglês (menor). Se o idioma for inglês, o nome aparece uma vez só.
 */
export function displayNames(card: Pick<CardDTO, "name" | "namePt">, language: string) {
  if (language === "pt" && card.namePt && card.namePt !== card.name) {
    return { title: card.namePt, subtitle: card.name };
  }
  return { title: card.name, subtitle: null };
}

/** Converte "{2}{W}{U}" em "2WU" — custo de mana em texto, sem símbolos gráficos. */
export function manaCostText(manaCost: string | null) {
  if (!manaCost) return "";
  return manaCost.replace(/[{}]/g, "").replace(/\/\//g, " // ");
}

export type FrameColor =
  | "white"
  | "blue"
  | "black"
  | "red"
  | "green"
  | "gold"
  | "colorless"
  | "land";

/** Cor da moldura interna do cartão textual. A borda externa é sempre preta. */
export function frameColor(card: Pick<CardDTO, "colors" | "typeLine">): FrameColor {
  if (card.typeLine?.includes("Land")) return "land";
  const colors = card.colors;
  if (colors.length > 1) return "gold";
  switch (colors) {
    case "W":
      return "white";
    case "U":
      return "blue";
    case "B":
      return "black";
    case "R":
      return "red";
    case "G":
      return "green";
    default:
      return "colorless";
  }
}

export const FRAME_HEX: Record<FrameColor, string> = {
  white: "#f4efd9",
  blue: "#b9d4ec",
  black: "#b9b2ad",
  red: "#f0b5a3",
  green: "#b7d6b4",
  gold: "#e8cf7c",
  colorless: "#d3d6da",
  land: "#d8c7ad",
};

export function formatUsd(v: number | null | undefined) {
  return v == null ? "—" : `US$ ${v.toFixed(2)}`;
}
