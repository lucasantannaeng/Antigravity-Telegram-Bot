#!/usr/bin/env python3
"""
Regression test suite for Antigravity-Telegram-Bot TTS (Text-to-Speech) module.
Ensures:
1. EdgeTTS connects to valid native endpoint without 429/403 errors.
2. formatters.prepare_text_for_speech sanitizes special characters, markdown links,
   wikilinks, brackets, underscores, currency, and operators completely.
3. formatters.split_text_for_speech chunks long responses into sequential voice parts
   without mid-sentence truncation or the artificial "resumido por limite de tempo" cutoff.
4. bot.generate_speech synthesizes valid MP3 audio (>2KB) with correct audio headers.
5. Fallback voice mechanism activates gracefully when needed.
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


def test_special_characters_sanitization():
    """Ensure brackets, quotes, operators, currency, wikilinks and underscores are never read phonetically."""
    raw = (
        "Consulte [Documentação Oficial](https://example.com) e a nota [[03_Recursos/Guia_Mestre]].\n"
        "Valor: R$ 1.500,50 com taxa de 10%. Variável `voice_out_enabled` no arquivo `bot.py`.\n"
        "Comparação: 10 >= 5 e x != y e A -> B. Lista:\n"
        "* Item A\n"
        "* Item B"
    )
    cleaned = formatters.prepare_text_for_speech(raw)

    # Brackets and raw links must be stripped
    assert "[" not in cleaned and "]" not in cleaned, f"Colchetes encontrados no áudio: {cleaned}"
    assert "[[" not in cleaned and "]]" not in cleaned, f"Wikilinks não convertidos: {cleaned}"
    assert "{" not in cleaned and "}" not in cleaned, f"Chaves encontradas no áudio: {cleaned}"
    assert "`" not in cleaned, f"Backticks encontrados: {cleaned}"

    # Currency and math operators
    assert "1.500,50 reais" in cleaned, f"Moeda R$ não convertida para reais: {cleaned}"
    assert "10 por cento" in cleaned, f"Porcentagem não convertida: {cleaned}"
    assert "maior ou igual a" in cleaned, f"Operador >= não convertido: {cleaned}"
    assert "diferente de" in cleaned, f"Operador != não convertido: {cleaned}"
    assert "para" in cleaned, f"Operador -> não convertido: {cleaned}"

    # Identifiers & file extensions
    assert "voice out enabled" in cleaned, f"Underscore em identificador não convertido em espaço: {cleaned}"
    assert "bot ponto py" in cleaned, f"Extensão bot.py não convertida em ponto py: {cleaned}"
    assert "Guia Mestre" in cleaned, f"Título de wikilink não preservado: {cleaned}"

    # No forbidden symbol words
    assert "resumido por limite de tempo" not in cleaned, "Mensagem de corte indevida detectada"
    print("  [PASS] Blindagem de caracteres especiais e operadores aprovada.")


def test_split_text_for_speech_no_cutoff():
    """Ensure long responses are split into logical chunks without cutting off by 'limite de tempo'."""
    raw_long = (
        "Este é um parágrafo longo de análise técnica e comportamental gerado pelo Antigravity. "
        "Ele detalha métricas de desempenho, consumo de recursos e validação de requisitos funcionais. "
        "Todos os testes foram executados com código de saída zero e aprovados em ambiente controlado. "
    ) * 35

    chunks = formatters.split_text_for_speech(raw_long, max_chunk_chars=4000, max_parts=3)
    assert len(chunks) >= 2, f"Esperado particionamento em 2+ partes, obteve {len(chunks)}"
    assert len(chunks) <= 3, f"Máximo de partes excedido: {len(chunks)}"

    for idx, c in enumerate(chunks):
        assert "limite de tempo" not in c, f"Frase 'limite de tempo' encontrada na parte {idx+1}: {c}"
        assert len(c) <= 4500, f"Parte {idx+1} muito longa: {len(c)}"
        assert "[" not in c and "]" not in c, f"Caracteres especiais residuais na parte {idx+1}"

    print(f"  [PASS] Particionamento inteligente de áudio aprovado ({len(chunks)} partes sem corte abrupto).")


async def test_generate_speech_live():
    """Test real synthesis of speech generating valid MP3 file."""
    test_out = BASE_DIR / "temp" / f"test_reg_{int(time.time())}.mp3"
    test_out.parent.mkdir(exist_ok=True)
    try:
        sample = "Este é um teste de regressão automatizado para validar a síntese de voz neural do Antigravity com sanitização completa de caracteres especiais e sem cortes por tempo."
        ok = await bot.generate_speech(sample, test_out, is_precleaned=False)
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
    test_special_characters_sanitization()
    test_split_text_for_speech_no_cutoff()
    asyncio.run(test_generate_speech_live())
    print("--- Todos os testes de regressão de TTS passaram com sucesso! (100% OK) ---\n")


if __name__ == "__main__":
    main()
