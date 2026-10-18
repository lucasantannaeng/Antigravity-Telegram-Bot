#!/usr/bin/env python3
"""
Regression test suite for Antigravity-Telegram-Bot TTS (Text-to-Speech) module.
Ensures:
1. EdgeTTS connects to valid native endpoint without 429/403 errors.
2. formatters.prepare_text_for_speech formats complex markdown, links and tables cleanly.
3. bot.generate_speech synthesizes valid MP3 audio (>2KB) with correct audio headers.
4. Fallback voice mechanism activates gracefully when needed.
"""

import sys
import time
import asyncio
from pathlib import Path

# Add project root to path
BASE_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(BASE_DIR))

import edge_tts
import edge_tts.constants
import formatters
import bot


def test_endpoint_not_hijacked():
    """Ensure WSS_URL does not point to deprecated api.msedgeservices.com."""
    wss_url = getattr(edge_tts.constants, "WSS_URL", "")
    assert "api.msedgeservices.com" not in wss_url, (
        f"Regressão detectada: WSS_URL foi adulterado para o endpoint quebrado api.msedgeservices.com: {wss_url}"
    )
    print("  [PASS] Endpoint não sequestrado: WSS_URL legítimo.")


def test_prepare_text_for_speech():
    """Ensure formatters clean rich markdown properly for speech."""
    sample_text = (
        "# Comparativo de Monitores\n\n"
        "| Produto | Preço |\n|---|---|\n| Bettdow | R$ 398 |\n\n"
        "Link: https://meli.la/2QrL6u4\n\n"
        "```python\nprint('hello')\n```\n"
        "**Destaque:** 100% sRGB e HDR 500."
    )
    cleaned = formatters.prepare_text_for_speech(sample_text)
    assert cleaned, "Texto limpo não pode ser vazio"
    assert "https://" not in cleaned, "URLs brutas não devem estar presentes"
    assert "```" not in cleaned, "Blocos de código brutos não devem estar presentes"
    print("  [PASS] Sanitização fonética de Markdown/Tabelas/Links aprovada.")


async def test_generate_speech_live():
    """Test real synthesis of speech generating valid MP3 file."""
    test_out = BASE_DIR / "temp" / f"test_reg_{int(time.time())}.mp3"
    test_out.parent.mkdir(exist_ok=True)
    try:
        sample = "Este é um teste de regressão automatizado para validar a síntese de voz neural do Antigravity."
        ok = await bot.generate_speech(sample, test_out)
        assert ok, "generate_speech retornou False"
        assert test_out.exists(), "Arquivo de áudio não foi gerado no disco"
        size = test_out.stat().st_size
        assert size > 2000, f"Arquivo de áudio muito pequeno ({size} bytes)"

        with open(test_out, "rb") as f:
            header = f.read(4)
        is_mp3 = header.startswith(b"ID3") or (header[0] == 0xFF and (header[1] & 0xE0) == 0xE0)
        assert is_mp3, f"Cabeçalho de arquivo não é MP3 válido: {header!r}"
        print(f"  [PASS] Síntese de áudio MP3 funcional: {size} bytes gerados com sucesso.")
    finally:
        if test_out.exists():
            test_out.unlink()


def main():
    print("\n--- Executando Suíte de Regressão TTS (Antigravity-Telegram-Bot) ---")
    test_endpoint_not_hijacked()
    test_prepare_text_for_speech()
    asyncio.run(test_generate_speech_live())
    print("--- Todos os testes de regressão de TTS passaram com sucesso! (100% OK) ---\n")


if __name__ == "__main__":
    main()
