import { Stack } from "expo-router";
import { StatusBar } from "expo-status-bar";
import { LanguageProvider } from "../language";
import { colors } from "../theme";

export default function RootLayout() {
  return (
    <LanguageProvider>
      <StatusBar style="dark" />
      <Stack
        screenOptions={{
          headerStyle: { backgroundColor: colors.paper },
          headerTintColor: colors.ink,
          contentStyle: { backgroundColor: colors.paper },
        }}
      >
        <Stack.Screen name="index" options={{ title: "Cardorama" }} />
        <Stack.Screen name="catalogo" options={{ title: "Catálogo" }} />
        <Stack.Screen name="colecao" options={{ title: "Coleção" }} />
        <Stack.Screen name="pastas/index" options={{ title: "Pastas" }} />
        <Stack.Screen name="pastas/[id]" options={{ title: "Pasta" }} />
      </Stack>
    </LanguageProvider>
  );
}
