# Findings - Varredura e Blindagem 24/7 (Antigravity Telegram Bot & LinkedIn Pipeline)

## Causas-Raiz Identificadas e Sanadas:

1. **Bot Inativo / Falha de Boot ("O bot parece que não inicia se eu reiniciar o pc")**:
   - O agendador `AntigravityTelegramBot_24_7` tentava rodar como `SYSTEM`, o que desviava o `%USERPROFILE%` para `systemprofile`, quebrando as credenciais do Google Antigravity e o acesso a arquivos do usuário (`C:\Users\Luca Rodrigues`).
   - O script de inicialização do Windows (`Startup\Antigravity_Telegram_Bot.vbs`) chamava `run-hidden.vbs` sem o parâmetro `--supervise`, despachando em modo detached e nunca reiniciando se ocorresse interrupção temporária de DNS/rede (`getaddrinfo failed`).
   - No `bot.py`, o loop de polling chamava `run_polling()` repetidamente na mesma instância após queda, o que levantava `RuntimeError` na biblioteca `python-telegram-bot` v22.8.
   - **Correção**: Tarefa reagendada sob `NOTEBOOK\Luca Rodrigues` com `RunLevel Highest`, `--supervise`, reinício automático em 1 min e tempo limite infinito. Script de startup atualizado para repassar `--supervise`. `bot.py` atualizado para finalizar com código 1 em queda fatal de polling para que o supervisor VBS/TaskScheduler instancie um processo limpo imediatamente.

2. **Botões do LinkedIn Inoperantes ("Os botões da função /linkedin não funcionam")**:
   - Causa primária: o processo do bot estava offline desde 24/10/2026, logo as requisições de callback (`pub_li:`, `drop_li:`, `regen_li:`) sofriam timeout na infraestrutura do Telegram com spinner infinito.
   - Causa secundária: na formatação de callbacks com `parse_mode=ParseMode.HTML`, variáveis contendo títulos de notas e saídas de erro de subprocesso Node não eram tratadas com `html.escape`. Caracteres como `<` ou `&` (ex: `<anonymous>` em stack traces) causavam erro de `Can't parse entities` no Telegram.
   - **Correção**: Implementado `html.escape` em todos os parâmetros interpolados e criada a função de fallback `safe_edit_callback_text` para garantir que falhas de parsing sejam convertidas em texto legível sem quebrar o fluxo. Migração da coluna `angle` na tabela `linkedin_queue` garantida no SQLite.

3. **Áudio TTS Não Enviado Junto ao Texto ("As mensagens não estão sendo geradas em texto e depois em audio sanitizado")**:
   - No schema `user_settings` e em `get_settings()`, a flag `voice_out_enabled` possuía default `0` (False).
   - O registro do chat no banco `state.db` estava setado como 0.
   - **Correção**: Padrão redefinido para `1` (True) no schema e código. Registros no `state.db` atualizados com `UPDATE user_settings SET voice_out_enabled = 1`. A rota de entrega `send_smart_delivery` agora despacha texto e áudio Edge Neural TTS sanitizado automaticamente.

4. **Corte de Áudio por Limite de Tempo & Falha de Sanitização Fonética (07/11/2026)**:
   - **Corte por Limite de Tempo**:
     - No `formatters.py`, a função `prepare_text_for_speech` continha truncamento rígido com injeção literal da frase: `" Áudio completo resumido por limite de tempo. Confira todos os detalhes no texto do chat."` em respostas superiores a 6.000 caracteres.
     - No `bot.py`, `send_voice` utilizava o timeout de escrita padrão curto da biblioteca HTTPX (20s). Em áudios longos (2-5MB), a chamada levantava invariavelmente `TTS delivery error: Timed out` (evidenciado no log às 12:21:17 de 07/11/2026).
     - **Correção**: Implementada a função `split_text_for_speech(text, max_chunk_chars=4500, max_parts=3)`, que divide respostas longas em mensagens de voz sequenciais (`🎙️ Resposta em Áudio (Parte 1/2)`), respeitando limites de parágrafo e pontuação sem corte mid-sentence. Timeouts de `send_voice` expandidos para `write_timeout=180.0, read_timeout=120.0` e `ApplicationBuilder` blindado com `HTTPXRequest`.
   - **Sanitização Fonética Deficiente**:
     - Links Markdown `[Texto](url)` tinham apenas a URL substituída, preservando `[Texto]( link... )` e fazendo o TTS pronunciar "abre colchete Texto fecha colchete abre parênteses...".
     - Identificadores com underscore (ex: `voice_out_enabled`, `bot.py`) eram soletrados como "voice underline out underline enabled".
     - Regex de normalização de pontuação `\s*([.,!?;:])\s* -> \1 ` inseria espaços indevidos em decimais, milhares e horários (`1. 500, 50`, `14: 30`, `bot. py`), gerando pausas artificiais de fim de frase.
     - Símbolos matemáticos, operadores e moedas (`R$ 150,00`, `10%`, `->`, `!=`, `==`, `>=`, `<=`, `[[wikilinks]]`) não eram convertidos para prosa falada natural em português.
     - **Correção**: Sanitizador integral no `formatters.py` com conversão de links Markdown para texto âncora puro, wikilinks para nome da nota, eliminação de colchetes/parênteses/aspas, conversão de `_` em espaço, expansão monetária (`R$ 1.500,50` -> `1.500,50 reais`), porcentagens (`10 por cento`), operadores (`diferente de`, `maior ou igual a`, `para`), extensões (`.py` -> `ponto py`) e proteção estrita de enclises pronominais legítimas (`Lembre-se`, `diga-me`).
