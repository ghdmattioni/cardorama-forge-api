import { displayNames, type ItemDTO } from "@cardorama/shared";
import { useState } from "react";
import { Alert, Modal, StyleSheet, Text, TextInput, View } from "react-native";
import { api } from "../client";
import { useLanguage } from "../language";
import { colors } from "../theme";
import { Button } from "./ui";

/** Ações do exemplar: editar data, preço e descrição, duplicar e remover. */
export function ItemActions({
  item,
  onClose,
  onChanged,
}: {
  item: ItemDTO | null;
  onClose: () => void;
  onChanged: () => void;
}) {
  const { language } = useLanguage();
  const [price, setPrice] = useState("");
  const [date, setDate] = useState("");
  const [notes, setNotes] = useState("");
  const [editing, setEditing] = useState(false);

  if (!item) return null;
  const title = displayNames(item.card, language).title;

  const startEdit = () => {
    setPrice(item.pricePaid?.toString() ?? "");
    setDate(item.purchasedAt ?? "");
    setNotes(item.notes ?? "");
    setEditing(true);
  };

  const done = () => {
    setEditing(false);
    onClose();
    onChanged();
  };

  return (
    <Modal transparent animationType="fade" visible onRequestClose={onClose}>
      <View style={styles.backdrop}>
        <View style={styles.sheet}>
          <Text style={styles.title}>{title}</Text>
          {editing ? (
            <>
              <TextInput value={price} onChangeText={setPrice} placeholder="Preço pago (R$)" keyboardType="decimal-pad" style={styles.input} />
              <TextInput value={date} onChangeText={setDate} placeholder="Data da compra (AAAA-MM-DD)" style={styles.input} />
              <TextInput value={notes} onChangeText={setNotes} placeholder="Descrição" multiline style={[styles.input, { minHeight: 60 }]} />
              <Button
                title="Salvar"
                variant="dark"
                onPress={async () => {
                  await api.updateItem(item.id, {
                    pricePaid: price ? Number(price.replace(",", ".")) : null,
                    purchasedAt: date || null,
                    notes: notes || null,
                  });
                  done();
                }}
              />
              <Button title="Cancelar" variant="outline" onPress={() => setEditing(false)} />
            </>
          ) : (
            <>
              <Button title="Editar data, preço e descrição" variant="outline" onPress={startEdit} />
              <Button
                title="Duplicar"
                variant="outline"
                onPress={async () => {
                  await api.duplicateItem(item.id);
                  done();
                }}
              />
              <Button
                title="Remover"
                variant="outline"
                onPress={() => {
                  const where = item.binderId ? ` (página ${item.page}, bolso ${(item.slot ?? 0) + 1})` : "";
                  Alert.alert("Remover exemplar", `Remover este exemplar de ${title}${where}?`, [
                    { text: "Cancelar", style: "cancel" },
                    {
                      text: "Remover",
                      style: "destructive",
                      onPress: async () => {
                        await api.deleteItem(item.id);
                        done();
                      },
                    },
                  ]);
                }}
              />
              <Button title="Fechar" variant="dark" onPress={onClose} />
            </>
          )}
        </View>
      </View>
    </Modal>
  );
}

const styles = StyleSheet.create({
  backdrop: { flex: 1, backgroundColor: "#0006", justifyContent: "flex-end" },
  sheet: { backgroundColor: colors.paper, padding: 20, gap: 10, borderTopLeftRadius: 16, borderTopRightRadius: 16 },
  title: { fontSize: 17, fontWeight: "700", color: colors.ink, marginBottom: 4 },
  input: { backgroundColor: "#fff", borderWidth: 1, borderColor: colors.border, borderRadius: 8, padding: 10 },
});
