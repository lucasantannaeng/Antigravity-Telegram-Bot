# Progress - Antigravity Telegram Bot 24/7 Resilience & Voice Delivery

- **26/10/2026**:
  - `bot.py`: implementado `html.escape`, `safe_edit_callback_text`, default `voice_out_enabled = 1`, tolerância de 90s em `wait_for_network`, migração de schema `angle` no `linkedin_queue`.
  - `state.db`: registros de `user_settings` atualizados para voz ativada.
  - `register-boot-task.ps1`: reescrito para registrar `AntigravityTelegramBot_24_7` sob o usuário `NOTEBOOK\Luca Rodrigues` com `--supervise` e auto-reinício.
  - `Startup\Antigravity_Telegram_Bot.vbs`: atualizado para repassar `--supervise`.
  - Tarefa iniciada no Task Scheduler: Processo ativo verificado (PID 16052, `python.exe bot.py`).
  - Suíte de regressão `test_suite.py`: 11/11 testes aprovados (100% OK).
  - Suíte de regressão `test_tts_regression.py`: 3/3 testes aprovados (100% OK).
  - Suíte de regressão `tests/linkedin-publisher.test.mjs`: 9/9 testes aprovados (100% OK).
  - Diagnóstico `doctor.py`: todos os subsistemas operacionais e saudáveis (Telegram API, Antigravity CLI, Hermes Agent, FreeLLM, Daemon :8765, STT, TTS, SQLite).
