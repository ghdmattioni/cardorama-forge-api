import { formatUsd, type CardDTO } from "@cardorama/shared";
import { useEffect, useState } from "react";
import { FlatList, StyleSheet, Text, TextInput, View } from "react-native";
import { api, authClient } from "../client";
import { CardCaption, CardView } from "../components/CardView";
import { Button } from "../components/ui";
import { colors } from "../theme";

export default function Catalog() {
  const { data: session } = authClient.useSession();
  const [q, setQ] = useState("");
  const [page, setPage] = useState(1);
  const [results, setResults] = useState<CardDTO[]>([]);
  const [hasMore, setHasMore] = useState(false);
  const [loading, setLoading] = useState(false);
  const [message, setMessage] = useState<string | null>(null);

  useEffect(() => {
    const t = setTimeout(async () => {
      if (q.trim().length < 2) {
        setResults([]);
        setHasMore(false);
        return;
      }
      setLoading(true);
      try {
        const res = await api.searchCards(q, page);
        setResults((prev) => (page === 1 ? res.data : [...prev, ...res.data]));
        setHasMore(res.hasMore);
      } catch (e) {
        setMessage(e instanceof Error ? e.message : "Erro na busca");
      } finally {
        setLoading(false);
      }
    }, 350);
    return () => clearTimeout(t);
  }, [q, page]);

  async function add(card: CardDTO) {
    try {
      await api.addItem({ cardId: card.id });
      setMessage(`${card.name} adicionada à coleção.`);
    } catch (e) {
      setMessage(e instanceof Error ? e.message : "Não foi possível adicionar");
    }
  }

  return (
    <View style={styles.container}>
      <TextInput
        value={q}
        onChangeText={(t) => {
          setQ(t);
          setPage(1);
        }}
        placeholder="Nome da carta, em português ou inglês"
        autoFocus
        autoCorrect={false}
        style={styles.input}
      />
      {message && <Text style={styles.message}>{message}</Text>}
      <FlatList
        data={results}
        keyExtractor={(c) => c.id}
        numColumns={3}
        columnWrapperStyle={{ gap: 10 }}
        contentContainerStyle={{ gap: 14, paddingBottom: 40 }}
        onEndReached={() => hasMore && !loading && setPage((p) => p + 1)}
        onEndReachedThreshold={0.5}
        ListEmptyComponent={
          q.trim().length >= 2 && !loading ? <Text style={{ color: colors.muted }}>Nenhuma carta.</Text> : undefined
        }
        renderItem={({ item }) => (
          <View style={styles.cell}>
            <CardView card={item} />
            <CardCaption card={item} />
            <Text style={styles.price}>{formatUsd(item.priceUsd)}</Text>
            {session && <Button title="Adicionar" onPress={() => add(item)} />}
          </View>
        )}
      />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, padding: 12, gap: 10, backgroundColor: colors.paper },
  input: {
    backgroundColor: "#fff",
    borderWidth: 1,
    borderColor: colors.border,
    borderRadius: 8,
    paddingHorizontal: 12,
    paddingVertical: 10,
  },
  message: { backgroundColor: "#fff", padding: 8, borderRadius: 6, color: colors.ink },
  cell: { flex: 1 / 3, gap: 4 },
  price: { fontSize: 11, color: colors.muted },
});
