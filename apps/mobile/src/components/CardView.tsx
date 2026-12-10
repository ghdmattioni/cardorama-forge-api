import { displayNames, FRAME_HEX, frameColor, manaCostText, type CardDTO } from "@cardorama/shared";
import { Image } from "expo-image";
import { StyleSheet, Text, View } from "react-native";
import { useLanguage } from "../language";
import { colors } from "../theme";

/** Cartão textual: usado quando a carta não tem imagem no Scryfall. Borda externa sempre preta. */
export function TextCard({ card }: { card: CardDTO }) {
  const { language } = useLanguage();
  const names = displayNames(card, language);
  return (
    <View style={styles.textOuter}>
      <View style={[styles.textInner, { backgroundColor: FRAME_HEX[frameColor(card)] }]}>
        <View style={styles.row}>
          <View style={{ flex: 1 }}>
            <Text style={styles.title} numberOfLines={2}>
              {names.title}
            </Text>
            {names.subtitle && <Text style={styles.subtitle}>{names.subtitle}</Text>}
          </View>
          <Text style={styles.mana}>{manaCostText(card.manaCost)}</Text>
        </View>
        <Text style={styles.type} numberOfLines={1}>
          {card.typeLine}
        </Text>
        <Text style={styles.body} numberOfLines={8}>
          {card.oracleText}
        </Text>
      </View>
    </View>
  );
}

/** Imagem do Scryfall ou, se faltar, o cartão textual. "missing" deixa em preto e branco. */
export function CardView({ card, missing = false }: { card: CardDTO; missing?: boolean }) {
  const uri = card.imageNormal ?? card.imageSmall;
  return (
    <View style={missing ? styles.missing : undefined}>
      {uri ? (
        <Image
          source={{ uri }}
          style={styles.image}
          contentFit="cover"
          transition={150}
          accessibilityLabel={card.name}
        />
      ) : (
        <TextCard card={card} />
      )}
    </View>
  );
}

export function CardCaption({ card }: { card: CardDTO }) {
  const { language } = useLanguage();
  const names = displayNames(card, language);
  return (
    <View style={{ marginTop: 4 }}>
      <Text style={styles.captionTitle} numberOfLines={1}>
        {names.title}
      </Text>
      {names.subtitle && (
        <Text style={styles.captionSub} numberOfLines={1}>
          {names.subtitle}
        </Text>
      )}
      <Text style={styles.captionSub} numberOfLines={1}>
        {card.setCode.toUpperCase()} · #{card.collectorNumber}
      </Text>
    </View>
  );
}

const styles = StyleSheet.create({
  image: { width: "100%", aspectRatio: 63 / 88, borderRadius: 8, backgroundColor: "#0001" },
  // Preto e branco onde o sistema suporta o filtro; a opacidade reforça o efeito.
  missing: { opacity: 0.5, filter: [{ grayscale: 1 }] },
  textOuter: { width: "100%", aspectRatio: 63 / 88, borderRadius: 8, backgroundColor: "#000", padding: 4 },
  textInner: { flex: 1, borderRadius: 5, padding: 6, gap: 3 },
  row: { flexDirection: "row", gap: 4 },
  title: { fontSize: 11, fontWeight: "700", color: colors.ink },
  subtitle: { fontSize: 8, color: colors.ink, opacity: 0.7 },
  mana: { fontSize: 10, fontFamily: "monospace", color: colors.ink },
  type: { fontSize: 9, fontStyle: "italic", color: colors.ink },
  body: { fontSize: 8, color: colors.ink },
  captionTitle: { fontSize: 12, fontWeight: "600", color: colors.ink },
  captionSub: { fontSize: 10, color: colors.muted },
});
