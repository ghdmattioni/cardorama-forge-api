import { Link } from "expo-router";
import { Pressable, StyleSheet, Text, View } from "react-native";
import { authClient, signInWithGoogle } from "../client";
import { Button } from "../components/ui";
import { useLanguage } from "../language";
import { colors } from "../theme";

const LINKS = [
  { href: "/catalogo", label: "Catálogo", hint: "Buscar cartas e adicionar" },
  { href: "/colecao", label: "Coleção", hint: "Tenho / Não tenho" },
  { href: "/pastas", label: "Pastas", hint: "Pastas virtuais com bolsos" },
] as const;

export default function Home() {
  const { data: session, isPending } = authClient.useSession();
  const { language, setLanguage } = useLanguage();

  return (
    <View style={styles.container}>
      <Text style={styles.title}>Sua coleção de Magic, organizada.</Text>

      {!isPending &&
        (session ? (
          <View style={styles.row}>
            <Text style={{ color: colors.ink, flex: 1 }}>Olá, {session.user.name}</Text>
            <Button title="Sair" variant="outline" onPress={() => authClient.signOut()} />
          </View>
        ) : (
          <Button title="Entrar com Google" variant="dark" onPress={() => signInWithGoogle()} />
        ))}

      {LINKS.map((l) => (
        <Link key={l.href} href={l.href} asChild>
          <Pressable style={styles.card}>
            <Text style={styles.cardTitle}>{l.label}</Text>
            <Text style={styles.cardHint}>{l.hint}</Text>
          </Pressable>
        </Link>
      ))}

      <View style={styles.row}>
        <Text style={{ color: colors.muted, flex: 1 }}>Idioma dos nomes das cartas</Text>
        {["pt", "en"].map((lang) => (
          <Button
            key={lang}
            title={lang.toUpperCase()}
            variant={language === lang ? "dark" : "outline"}
            onPress={() => setLanguage(lang)}
          />
        ))}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, padding: 20, gap: 14, backgroundColor: colors.paper },
  title: { fontSize: 24, fontWeight: "700", color: colors.ink },
  row: { flexDirection: "row", alignItems: "center", gap: 8 },
  card: { padding: 16, borderRadius: 10, backgroundColor: "#fff", borderWidth: 1, borderColor: colors.border },
  cardTitle: { fontSize: 17, fontWeight: "600", color: colors.ink },
  cardHint: { color: colors.muted, marginTop: 2 },
});
