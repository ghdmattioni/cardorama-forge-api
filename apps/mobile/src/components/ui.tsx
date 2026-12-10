import { ActivityIndicator, Pressable, StyleSheet, Text, View, type PressableProps } from "react-native";
import { authClient, signInWithGoogle } from "../client";
import { colors } from "../theme";

export function Button({
  title,
  variant = "primary",
  ...props
}: PressableProps & { title: string; variant?: "primary" | "dark" | "outline" }) {
  return (
    <Pressable
      {...props}
      style={({ pressed }) => [
        styles.button,
        variant === "primary" && { backgroundColor: colors.accent },
        variant === "dark" && { backgroundColor: colors.ink },
        variant === "outline" && { borderWidth: 1, borderColor: colors.border },
        (pressed || props.disabled) && { opacity: 0.5 },
      ]}
    >
      <Text style={[styles.buttonText, variant === "outline" && { color: colors.ink }]}>{title}</Text>
    </Pressable>
  );
}

/** Mostra o conteúdo só para quem está logado. */
export function RequireLogin({ children }: { children: React.ReactNode }) {
  const { data: session, isPending } = authClient.useSession();
  if (isPending) return <Loading />;
  if (!session) {
    return (
      <View style={styles.center}>
        <Text style={{ marginBottom: 12, color: colors.ink }}>Entre para ver e organizar sua coleção.</Text>
        <Button title="Entrar com Google" variant="dark" onPress={() => signInWithGoogle()} />
      </View>
    );
  }
  return <>{children}</>;
}

export function Loading() {
  return (
    <View style={styles.center}>
      <ActivityIndicator color={colors.accent} />
    </View>
  );
}

const styles = StyleSheet.create({
  button: { paddingHorizontal: 14, paddingVertical: 9, borderRadius: 6, alignItems: "center" },
  buttonText: { color: "#fff", fontWeight: "600" },
  center: { flex: 1, alignItems: "center", justifyContent: "center", padding: 24, backgroundColor: colors.paper },
});
