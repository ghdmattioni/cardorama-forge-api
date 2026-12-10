import type { ItemDTO } from "@cardorama/shared";
import { useCallback, useEffect, useState } from "react";
import { FlatList, Pressable, StyleSheet, Text, View } from "react-native";
import { api } from "../client";
import { CardCaption, CardView } from "../components/CardView";
import { ItemActions } from "../components/ItemActions";
import { Loading, RequireLogin } from "../components/ui";
import { colors } from "../theme";

function Collection() {
  const [items, setItems] = useState<ItemDTO[] | null>(null);
  const [selected, setSelected] = useState<ItemDTO | null>(null);

  const load = useCallback(() => api.listItems().then(setItems), []);
  useEffect(() => {
    load();
  }, [load]);

  async function toggle(item: ItemDTO) {
    setItems((prev) => prev?.map((i) => (i.id === item.id ? { ...i, owned: !i.owned } : i)) ?? null);
    await api.updateItem(item.id, { owned: !item.owned });
  }

  if (!items) return <Loading />;
  const owned = items.filter((i) => i.owned).length;

  return (
    <View style={styles.container}>
      <Text style={styles.summary}>
        {owned} de {items.length} exemplares que você tem · toque para alternar, segure para opções
      </Text>
      <FlatList
        data={items}
        keyExtractor={(i) => i.id}
        numColumns={3}
        columnWrapperStyle={{ gap: 10 }}
        contentContainerStyle={{ gap: 14, paddingBottom: 40 }}
        ListEmptyComponent={<Text style={{ color: colors.muted }}>Sua coleção está vazia. Use o catálogo para adicionar cartas.</Text>}
        renderItem={({ item }) => {
          const copies = items.filter((o) => o.cardId === item.cardId).length;
          return (
            <Pressable style={styles.cell} onPress={() => toggle(item)} onLongPress={() => setSelected(item)}>
              <CardView card={item.card} missing={!item.owned} />
              {copies > 1 && <Text style={styles.badge}>×{copies}</Text>}
              <CardCaption card={item.card} />
            </Pressable>
          );
        }}
      />
      <ItemActions item={selected} onClose={() => setSelected(null)} onChanged={load} />
    </View>
  );
}

export default function CollectionScreen() {
  return (
    <RequireLogin>
      <Collection />
    </RequireLogin>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, padding: 12, gap: 10, backgroundColor: colors.paper },
  summary: { color: colors.muted, fontSize: 12 },
  cell: { flex: 1 / 3 },
  badge: {
    position: "absolute",
    top: 4,
    right: 4,
    backgroundColor: "#000a",
    color: "#fff",
    fontSize: 11,
    paddingHorizontal: 5,
    borderRadius: 4,
    overflow: "hidden",
  },
});
