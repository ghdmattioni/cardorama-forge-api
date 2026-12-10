"use client";

import { displayNames, FRAME_HEX, frameColor, manaCostText, type CardDTO } from "@cardorama/shared";
import { useLanguage } from "@/lib/language";

/** Cartão textual: usado quando a carta não tem imagem no Scryfall. */
export function TextCard({ card }: { card: CardDTO }) {
  const { language } = useLanguage();
  const names = displayNames(card, language);
  return (
    <div className="aspect-[63/88] w-full rounded-[4.5%] bg-black p-[3%]">
      <div
        className="flex h-full flex-col gap-1 rounded-[3%] p-2 text-[11px] leading-tight text-ink"
        style={{ background: FRAME_HEX[frameColor(card)] }}
      >
        <div className="flex items-start justify-between gap-1">
          <div>
            <p className="font-semibold">{names.title}</p>
            {names.subtitle && <p className="text-[9px] opacity-70">{names.subtitle}</p>}
          </div>
          <span className="shrink-0 font-mono">{manaCostText(card.manaCost)}</span>
        </div>
        <p className="border-y border-black/20 py-0.5 italic">{card.typeLine}</p>
        <p className="line-clamp-[10] whitespace-pre-line">{card.oracleText}</p>
        <p className="mt-auto text-[9px] opacity-70">
          {card.setCode.toUpperCase()} #{card.collectorNumber}
        </p>
      </div>
    </div>
  );
}

/** Imagem do Scryfall ou, se faltar, o cartão textual. */
export function CardView({ card, missing = false }: { card: CardDTO; missing?: boolean }) {
  const { language } = useLanguage();
  const { title } = displayNames(card, language);
  return (
    <div className={missing ? "missing transition" : "transition"}>
      {card.imageNormal || card.imageSmall ? (
        // eslint-disable-next-line @next/next/no-img-element
        <img
          src={card.imageNormal ?? card.imageSmall ?? ""}
          alt={title}
          loading="lazy"
          className="aspect-[63/88] w-full rounded-[4.5%] bg-black/10 object-cover"
        />
      ) : (
        <TextCard card={card} />
      )}
    </div>
  );
}

export function CardCaption({ card }: { card: CardDTO }) {
  const { language } = useLanguage();
  const names = displayNames(card, language);
  return (
    <div className="mt-1 text-xs">
      <p className="truncate font-medium">{names.title}</p>
      {names.subtitle && <p className="truncate text-[11px] opacity-60">{names.subtitle}</p>}
      <p className="truncate opacity-60">
        {card.setName} · #{card.collectorNumber}
      </p>
    </div>
  );
}
