/* Ligação do site e do admin.html com o banco de imóveis (Supabase).
   Sem estes dois campos, o site não mostra nenhum imóvel.

   Os dois valores são públicos por natureza: quem protege os dados são as regras
   de supabase/banco.sql. NUNCA colocar aqui a "secret key", a "service_role"
   nem a senha do banco. */
window.CONFIG_SUPABASE = {
  url: "https://yiagrajplotrzjdwsoio.supabase.co",
  chave: "sb_publishable_KjBsEXZtsRR9na7w-JEKHQ_YJR64Dw6"   // "Publishable key"
};
