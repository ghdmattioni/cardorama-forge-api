import {
  displayNames,
  gridColumns,
  pagePockets,
  pageSide,
  type BinderDetailDTO,
  type ItemDTO,
} from "@cardorama/shared";
import { Stack, useLocalSearchParams } from "expo-router";
import { useCallback, useEffect, useRef, useState } from "react";
import { Animated, FlatList, Modal, Pressable, StyleSheet, Text, View } from "react-native";
import { api } from "../../client";
import { CardView } from "../../components/CardView";
import { ItemActions } from "../../components/ItemActions";
import { Button, Loading, RequireLogin } from "../../components/ui";
import { useLanguage } from "../../language";
import { colors } from "../../theme";

function Binder({ id }: { id: string }) {
  const { language } = useLanguage();
  const [binder, setBinder] = useState<BinderDetailDTO | null>(null);
  const [page, setPage] = useState(1);
  const [moving, setMoving] = useState<ItemDTO | null>(null);
  const [actions, setActions] = useState<ItemDTO | null>(null);
  const [picking, setPicking] = useState<number | null>(null);
  const [loose, setLoose] = useState<ItemDTO[]>([]);
  const [error, setError] = useState<string | null>(null);
  const flip = useRef(new Animated.Value(1)).current;
  const direction = useRef(1);

  const load = useCallback(() => api.getBinder(id).then(setBinder), [id]);
  useEffect(() => {
    load().catch((e: Error) => setError(e.message));
  }, [load]);

  // Folhear em 1 segundo: ímpar vai da direita para a esquerda, par no sentido oposto.
  useEffect(() => {
    flip.setValue(0);
    Animated.timing(flip, { toValue: 1, duration: 1000, useNativeDriver: true }).start();
  }, [page, flip]);

  if (error) return <Text style={{ padding: 20, color: "#b91c1c" }}>{error}</Text>;
  if (!binder) return <Loading />;

  const pockets = pagePockets(binder.items, page, binder.pocketsPerPage);
  const cols = gridColumns(binder.pocketsPerPage);
  const side = pageSide(page);

  const go = (delta: number) => {
    const next = Math.min(binder.pages, Math.max(1, page + delta));
    if (next === page) return;
    direction.current = delta > 0 ? 1 : -1;
    setPage(next);
  };

  async function place(itemId: string, slot: number) {
    setError(null);
    try {
      setBinder(await api.placeItem(id, { itemId, page, slot }));
    } catch (e) {
      setError(e instanceof Error ? e.message : "Erro ao mover a carta");
    }
  }

  async function toggle(item: ItemDTO) {
    setBinder((b) => b && { ...b, items: b.items.map((i) => (i.id === item.id ? { ...i, owned: !i.owned } : i)) });
    await api.updateItem(item.id, { owned: !item.owned });
  }

  async function onPocket(item: ItemDTO | null, slot: number) {
    if (moving) {
      await place(moving.id, slot);
      setMoving(null);
      return;
    }
    if (item) return toggle(item);
    setPicking(slot);
    const all = await api.listItems();
    setLoose(all.filter((i) => !i.binderId));
  }

  const rotate = flip.interpolate({
    inputRange: [0, 1],
    outputRange: [`${direction.current * -70}deg`, "0deg"],
  });

  return (
    <View style={styles.container}>
      <Stack.Screen options={{ title: binder.name }} />
      <View style={styles.nav}>
        <Button title="←" variant="outline" disabled={page === 1} onPress={() => go(-1)} />
        <Text style={{ color: colors.ink }}>
          Página {page} de {binder.pages}
        </Text>
        <Button title="→" variant="outline" disabled={page === binder.pages} onPress={() => go(1)} />
      </View>

      {moving && (
        <Text style={styles.hint}>
          Movendo {displayNames(moving.card, language).title}: toque no bolso de destino.{" "}
          <Text style={{ textDecorationLine: "underline" }} onPress={() => setMoving(null)}>
            Cancelar
          </Text>
        </Text>
      )}

      <View>
        {/* Marcador lateral: à esquerda nas páginas ímpares, à direita nas pares */}
        <View style={[styles.marker, side === "right" ? { left: -6 } : { right: -6 }]} />
        <Animated.View
          style={[
            styles.page,
            { opacity: flip, transform: [{ perspective: 1200 }, { rotateY: rotate }] },
          ]}
        >
          {pockets.map((item, slot) => (
            <Pressable
              key={slot}
              style={[styles.pocket, { width: `${100 / cols - 2}%` }, moving && styles.pocketTarget]}
              onPress={() => onPocket(item, slot)}
              onLongPress={() => item && setMoving(item)}
            >
              {item ? (
                <View>
                  <CardView card={item.card} missing={!item.owned} />
                  <Pressable style={styles.more} onPress={() => setActions(item)} hitSlop={8}>
                    <Text style={{ color: "#fff", fontWeight: "700" }}>⋯</Text>
                  </Pressable>
                </View>
              ) : (
                <View style={styles.empty}>
                  <Text style={{ color: "#fff6", fontSize: 22 }}>+</Text>
                </View>
              )}
            </Pressable>
          ))}
        </Animated.View>
      </View>
      <Text style={styles.hint}>Toque para Tenho / Não tenho · segure para mover · ⋯ para opções</Text>

      <ItemActions item={actions} onClose={() => setActions(null)} onChanged={load} />

      <Modal visible={picking !== null} transparent animationType="slide" onRequestClose={() => setPicking(null)}>
        <View style={styles.backdrop}>
          <View style={styles.sheet}>
            <Text style={styles.sheetTitle}>
              Colocar no bolso {(picking ?? 0) + 1} da página {page}
            </Text>
            <FlatList
              data={loose}
              keyExtractor={(i) => i.id}
              ListEmptyComponent={<Text style={{ color: colors.muted }}>Todas as suas cartas já estão em pastas.</Text>}
              renderItem={({ item }) => (
                <Pressable
                  style={styles.option}
                  onPress={async () => {
                    if (picking !== null) await place(item.id, picking);
                    setPicking(null);
                  }}
                >
                  <Text style={{ color: colors.ink }}>{displayNames(item.card, language).title}</Text>
                  <Text style={{ color: colors.muted, fontSize: 12 }}>
                    {item.card.setCode.toUpperCase()} #{item.card.collectorNumber}
                  </Text>
                </Pressable>
              )}
            />
            <Button title="Fechar" variant="dark" onPress={() => setPicking(null)} />
          </View>
        </View>
      </Modal>
    </View>
  );
}

export default function BinderScreen() {
  const { id } = useLocalSearchParams<{ id: string }>();
  return <RequireLogin>{id ? <Binder id={id} /> : null}</RequireLogin>;
}

const styles = StyleSheet.create({
  container: { flex: 1, padding: 12, gap: 10, backgroundColor: colors.paper },
  nav: { flexDirection: "row", alignItems: "center", justifyContent: "space-between" },
  page: {
    flexDirection: "row",
    flexWrap: "wrap",
    justifyContent: "space-between",
    rowGap: 8,
    padding: 8,
    borderRadius: 10,
    backgroundColor: colors.binder,
  },
  marker: { position: "absolute", top: 20, width: 6, height: 60, borderRadius: 3, backgroundColor: colors.accent, zIndex: 1 },
  pocket: { borderRadius: 6, padding: 2, backgroundColor: "#0004" },
  pocketTarget: { borderWidth: 1, borderColor: "#fff6", borderStyle: "dashed" },
  empty: { aspectRatio: 63 / 88, alignItems: "center", justifyContent: "center" },
  more: { position: "absolute", top: 2, right: 2, backgroundColor: "#0008", borderRadius: 4, paddingHorizontal: 6 },
  hint: { fontSize: 12, color: colors.muted, textAlign: "center" },
  backdrop: { flex: 1, backgroundColor: "#0006", justifyContent: "flex-end" },
  sheet: { maxHeight: "75%", backgroundColor: colors.paper, padding: 16, gap: 10, borderTopLeftRadius: 16, borderTopRightRadius: 16 },
  sheetTitle: { fontSize: 16, fontWeight: "700", color: colors.ink },
  option: { paddingVertical: 10, borderBottomWidth: 1, borderBottomColor: colors.border },
});
