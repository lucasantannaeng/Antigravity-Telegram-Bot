# Antigravity Telegram Bot - Task Plan (Remediação e Blindagem 24/7)

## Metas & Diagnóstico
- [x] Diagnóstico completo do bot offline e das falhas de inicialização pós-reboot.
- [x] Correção da persistência no boot: Task Scheduler (`AntigravityTelegramBot_24_7`) registrado no perfil do usuário (`NOTEBOOK\Luca Rodrigues`) com `--supervise` e auto-reinício.
- [x] Atualização do lançador de inicialização do Windows (`%APPDATA%\...\Startup\Antigravity_Telegram_Bot.vbs`) para repassar `--supervise`.
- [x] Blindagem do loop de resiliência e polling do bot com tolerância de até 90s para estabilização de rede no boot (`wait_for_network`).
- [x] Correção da entrega de áudio (TTS): padronização de `voice_out_enabled = 1` no schema, defaults e atualização da tabela `user_settings` no `state.db`.
- [x] Blindagem de callbacks do `/linkedin` (`pub_li:`, `drop_li:`, `regen_li:`): escape seguro de HTML (`html.escape`), migração automática de coluna `angle` no `linkedin_queue` e tratamento `safe_edit_callback_text` contra erros de entidade do Telegram.
- [x] Execução de testes de regressão automatizados (`test_suite.py`, `test_tts_regression.py`, `tests/linkedin-publisher.test.mjs`).
- [x] Verificação empírica com `doctor.py` e validação da liveness do processo.
- [x] Diagnóstico da causa-raiz do corte de áudio por limite de tempo e leitura fonética de caracteres especiais.
- [x] Reformulação do motor fonético em `formatters.py`: sanitização de 100% dos colchetes, parênteses, aspas, operadores, wikilinks, identificadores (`_` -> espaço), moedas (`R$` -> reais) e extensões (`.py` -> `ponto py`).
- [x] Implementação de `split_text_for_speech` para divisão em partes sequenciais (`Parte 1/N`) sem corte abrupto por "limite de tempo".
- [x] Blindagem de timeouts de upload no `bot.py` (`HTTPXRequest` + `send_voice` com `write_timeout=180.0`).
- [x] Expansão da suíte de testes de regressão (`test_formatters.py` com 12/12 aprovados e `test_tts_regression.py` com 5/5 aprovados).
- [x] Reinício do processo com supervisor e validação de liveness em produção.
