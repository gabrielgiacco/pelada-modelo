# Pelada (modelo para vender)

App de pelada com mensalidade. Cada cliente tem um código de ativação, e a pelada dele fica na nuvem (Supabase `pelada-modelo`), com link para o grupo acompanhar ao vivo.

## Configuração (uma vez só)
1. No Supabase, abra o projeto **pelada-modelo**, vá em **SQL Editor → New query**, cole todo o `supabase/schema.sql` e clique em **Run**.
2. Abra `ferramentas/painel.html` no computador e entre com a senha do painel. Troque a senha em **Ajustes**.
3. Em **Ajustes**, coloque o link do app da Vercel.

## A cada cliente
1. No painel, em **Novo cliente**, preencha nome, WhatsApp e período, e clique em **Criar código**.
2. Clique em **Mandar código**. O WhatsApp abre com o link, o código e as instruções.
3. Pagou: **Pagou +1 mês**. Não pagou: no dia seguinte ao vencimento, o app trava sozinho.
4. **Bloquear** trava na hora (o app dele e de todo mundo que tem o link).
5. **Cobrar** abre o WhatsApp do cliente com uma mensagem de cobrança.

## O que o cliente tem
- Na primeira vez, configura nome, cor, Pix e jogadores. Depois, muda tudo em Painel → Config.
- **Enviar link para acompanhar**: o grupo vê timer, placar e times ao vivo, sem poder mexer.
- **Enviar link para organizar**: quem ajuda pode mexer em tudo.
- Backup: **Baixar backup** e **Restaurar backup**.

## Observações
- A pasta `ferramentas/` e o `supabase/` não vão para o site (`.vercelignore`).
- Sem internet, o app continua funcionando com os dados do celular até a data de vencimento.
- O plano grátis do Supabase pausa o projeto depois de 7 dias sem nenhum acesso. Com clientes usando toda semana, isso não acontece.
