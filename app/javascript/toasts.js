// The toasts of the client (docs/reference/keyboard.md § Retorno): the server renders the Ui::Toast in
// a <template> beside what may need it, and this appends a copy to the shell's #toasts region, where
// it counts its time and leaves like a flash toast.
export function showToast(template) {
  const region = document.getElementById("toasts")
  if (region && template) region.append(template.content.cloneNode(true))
}
