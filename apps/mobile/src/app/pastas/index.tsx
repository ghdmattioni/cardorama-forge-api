import type { BinderDTO } from "@cardorama/shared";
import { Link } from "expo-router";
import { useCallback, useEffect, useState } from "react";
import { FlatList, Pressable, StyleSheet, Text, TextInput, View } from "react-native";
import { api } from "../../client";
import { Button, Loading, RequireLogin } from "../../components/ui";
import { colors } from "../../theme";

function Binders() {
  const [binders, setBinders] = useState<BinderDTO[] | null>(null);
  const [name, setName] = useState("");
  const [pages, setPages] = useState("20");
  const [pockets, setPockets] = useState(9);

  const load = useCallback(() => api.listBinders().then(setBinders), []);
  useEffect(() => {
    load();
  }, [load]);

  async function create() {
    if (!name.trim()) return;
    await api.createBinder({ name, pages: Math.max(1, Number(pages) || 20), pocketsPerPage: pockets });
    setName("");
    load();
  }

  if (!binders) return <Loading />;

  return (
    <View style={styles.container}>
      <View style={styles.form}>
        <TextInput value={name} onChangeText={setName} placeholder="Nome da nova pasta" style={styles.input} />
        <View style={styles.row}>
          <TextInput value={pages} onChangeText={setPages} keyboardType="number-pad" style={[styles.input, { width: 70 }]} />
          <Text style={{ color: colors.muted }}>páginas de</Text>
          {[4, 9, 12, 16].map((n) => (
            <Button key={n} title={String(n)} variant={pockets === n ? "dark" : "outline"} onPress={() => setPockets(n)} />
          ))}
        </View>
        <Button title="Criar pasta" onPress={create} />
      </View>
      <FlatList
        data={binders}
        keyExtractor={(b) => b.id}
        contentContainerStyle={{ gap: 10 }}
        ListEmptyComponent={<Text style={{ color: colors.muted }}>Você ainda não tem pastas.</Text>}
        renderItem={({ item }) => (
          <Link href={{ pathname: "/pastas/[id]", params: { id: item.id } }} asChild>
            <Pressable style={styles.card}>
              <Text style={styles.cardTitle}>{item.name}</Text>
              <Text style={{ color: colors.muted }}>
                {item.itemCount} de {item.pages * item.pocketsPerPage} bolsos · {item.pages} {item.pages === 1 ? "página" : "páginas"} de {item.pocketsPerPage}
              </Text>
            </Pressable>
          </Link>
        )}
      />
    </View>
  );
}

export default function BindersScreen() {
  return (
    <RequireLogin>
      <Binders />
    </RequireLogin>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, padding: 12, gap: 14, backgroundColor: colors.paper },
  form: { gap: 8, padding: 12, backgroundColor: "#fff", borderRadius: 10, borderWidth: 1, borderColor: colors.border },
  row: { flexDirection: "row", alignItems: "center", gap: 6, flexWrap: "wrap" },
  input: { backgroundColor: "#fff", borderWidth: 1, borderColor: colors.border, borderRadius: 8, padding: 10 },
  card: { padding: 14, backgroundColor: "#fff", borderRadius: 10, borderWidth: 1, borderColor: colors.border },
  cardTitle: { fontSize: 16, fontWeight: "600", color: colors.ink },
});
