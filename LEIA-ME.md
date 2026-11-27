# Pelada (modelo para vender)

App de pelada sem servidor. Cada comprador usa o mesmo link, e os dados ficam só no celular dele.

## Antes de publicar
1. O segredo `SEGREDO_ATIVACAO` já foi gerado e está igual no `index.html` e no `ferramentas/gerar-codigo.html`. Se trocar, troque nos dois.
2. Suba a pasta num repositório novo no GitHub e importe na Vercel (projeto novo, separado do futsalcma).

## A cada venda
1. Abra `ferramentas/gerar-codigo.html` no computador e clique em **Gerar novo código**.
2. Mande o link do app e o código para o comprador.
3. No primeiro acesso, ele digita o código e configura: nome, cor, Pix e jogadores.

## O que o comprador configura (Painel → Config)
- Nome e subtítulo da pelada
- Cor do app
- Chave Pix, tipo, nome, banco, cidade e valor. O QR Code e o "copia e cola" são gerados sozinhos.
- Backup: **Baixar backup** e **Restaurar backup**, para trocar de celular ou não perder os dados.

## Limitações
- Não sincroniza entre celulares: um celular controla a pelada.
- Limpar os dados do navegador apaga tudo, a não ser que exista um backup.
- O código de ativação segura a maioria, mas não é à prova de quem entende de programação.
