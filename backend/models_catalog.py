"""
Model catalog with all 21 Bedrock models ordered by pricing tier and use case.
Includes pricing estimates, capabilities, and recommended use cases.
"""

from dataclasses import dataclass
from typing import Literal

@dataclass
class BedrockModel:
    """Represents a Bedrock model with metadata."""
    tier_order: int
    tier_name: str
    display_name: str
    model_id: str
    pricing_input_per_1m: float  # USD
    pricing_output_per_1m: float  # USD
    use_case: str
    multimodal: bool
    reasoning_capable: bool
    provider: Literal["OpenAI", "Anthropic", "Amazon", "Google", "DeepSeek"]

# Catalog ordered by cost tier and use case
MODELS_CATALOG = [
    # Tier 1: Budget
    BedrockModel(
        tier_order=1,
        tier_name="Budget",
        display_name="Amazon Nova Lite",
        model_id="amazon.nova-lite-v1:0",
        pricing_input_per_1m=0.071,
        pricing_output_per_1m=0.284,
        use_case="Ultra-low-cost quick acknowledgments & cleanup",
        multimodal=False,
        reasoning_capable=False,
        provider="Amazon",
    ),
    # Tier 2: Budget
    BedrockModel(
        tier_order=2,
        tier_name="Budget",
        display_name="Google Gemma 3 12B IT",
        model_id="google.gemma-3-12b-it",
        pricing_input_per_1m=0.11,
        pricing_output_per_1m=0.34,
        use_case="Lightweight text rewriting & grammar fixes",
        multimodal=False,
        reasoning_capable=False,
        provider="Google",
    ),
    # Tier 3: Budget - OpenAI
    BedrockModel(
        tier_order=3,
        tier_name="Budget - OpenAI",
        display_name="OpenAI GPT-6 Luna",
        model_id="openai.gpt-6-luna",
        pricing_input_per_1m=0.10,
        pricing_output_per_1m=0.50,
        use_case="Fast, low-cost ChatGPT-style daily replies",
        multimodal=False,
        reasoning_capable=False,
        provider="OpenAI",
    ),
    # Tier 4: Budget
    BedrockModel(
        tier_order=4,
        tier_name="Budget",
        display_name="Anthropic Claude Haiku 5.5",
        model_id="anthropic.claude-haiku-5-5",
        pricing_input_per_1m=0.10,
        pricing_output_per_1m=0.50,
        use_case="Fast drafts & background preference extraction",
        multimodal=False,
        reasoning_capable=False,
        provider="Anthropic",
    ),
    # Tier 5: Budget - OpenAI
    BedrockModel(
        tier_order=5,
        tier_name="Budget - OpenAI",
        display_name="OpenAI GPT-5.6 Luna",
        model_id="openai.gpt-5.6-luna",
        pricing_input_per_1m=0.22,
        pricing_output_per_1m=1.32,
        use_case="Legacy lightweight GPT tier",
        multimodal=False,
        reasoning_capable=False,
        provider="OpenAI",
    ),
    # Tier 6: Analytical
    BedrockModel(
        tier_order=6,
        tier_name="Analytical",
        display_name="DeepSeek V3.2",
        model_id="deepseek.v3.2",
        pricing_input_per_1m=0.74,
        pricing_output_per_1m=2.22,
        use_case="Budget structured reasoning over CSV/Excel data",
        multimodal=False,
        reasoning_capable=True,
        provider="DeepSeek",
    ),
    # Tier 7: Multimodal
    BedrockModel(
        tier_order=7,
        tier_name="Multimodal",
        display_name="Amazon Nova 2 Lite",
        model_id="amazon.nova-2-lite-v1:0",
        pricing_input_per_1m=0.35,
        pricing_output_per_1m=2.95,
        use_case="Fast image & PDF parsing with 1M context",
        multimodal=True,
        reasoning_capable=False,
        provider="Amazon",
    ),
    # Tier 8: Mid - OpenAI
    BedrockModel(
        tier_order=8,
        tier_name="Mid - OpenAI",
        display_name="OpenAI GPT-6.1 Terra",
        model_id="openai.gpt-6.1-terra",
        pricing_input_per_1m=1.10,
        pricing_output_per_1m=5.50,
        use_case="Mid-tier OpenAI reasoning & document synthesis",
        multimodal=False,
        reasoning_capable=True,
        provider="OpenAI",
    ),
    # Tier 9: Default - OpenAI
    BedrockModel(
        tier_order=9,
        tier_name="Default - OpenAI",
        display_name="OpenAI GPT-6.2 Sol",
        model_id="openai.gpt-6.2-sol",
        pricing_input_per_1m=2.00,
        pricing_output_per_1m=10.00,
        use_case="Primary everyday model — crisp ChatGPT tone & accuracy",
        multimodal=False,
        reasoning_capable=True,
        provider="OpenAI",
    ),
    # Tier 10: Standard - OpenAI
    BedrockModel(
        tier_order=10,
        tier_name="Standard - OpenAI",
        display_name="OpenAI GPT-6.1 Sol",
        model_id="openai.gpt-6.1-sol",
        pricing_input_per_1m=2.00,
        pricing_output_per_1m=10.00,
        use_case="Previous-gen everyday Sol tier",
        multimodal=False,
        reasoning_capable=True,
        provider="OpenAI",
    ),
    # Tier 11: Standard - OpenAI
    BedrockModel(
        tier_order=11,
        tier_name="Standard - OpenAI",
        display_name="OpenAI GPT-6 Sol",
        model_id="openai.gpt-6-sol",
        pricing_input_per_1m=2.00,
        pricing_output_per_1m=10.00,
        use_case="Earlier Sol tier",
        multimodal=False,
        reasoning_capable=True,
        provider="OpenAI",
    ),
    # Tier 12: Standard
    BedrockModel(
        tier_order=12,
        tier_name="Standard",
        display_name="Anthropic Claude Sonnet 5.5",
        model_id="anthropic.claude-sonnet-5-5",
        pricing_input_per_1m=2.00,
        pricing_output_per_1m=10.00,
        use_case="Nuanced tone adjustments & structured Markdown",
        multimodal=False,
        reasoning_capable=True,
        provider="Anthropic",
    ),
    # Tier 13: Mid - OpenAI
    BedrockModel(
        tier_order=13,
        tier_name="Mid - OpenAI",
        display_name="OpenAI GPT-5.6 Terra",
        model_id="openai.gpt-5.6-terra",
        pricing_input_per_1m=2.20,
        pricing_output_per_1m=13.20,
        use_case="Legacy mid-tier GPT",
        multimodal=False,
        reasoning_capable=True,
        provider="OpenAI",
    ),
    # Tier 14: Legacy - OpenAI
    BedrockModel(
        tier_order=14,
        tier_name="Legacy - OpenAI",
        display_name="OpenAI GPT 5.4",
        model_id="openai.gpt-5.4",
        pricing_input_per_1m=2.50,
        pricing_output_per_1m=15.00,
        use_case="Legacy GPT-5.x drafting",
        multimodal=False,
        reasoning_capable=True,
        provider="OpenAI",
    ),
    # Tier 15: Pro
    BedrockModel(
        tier_order=15,
        tier_name="Pro",
        display_name="Anthropic Claude Opus 5.5",
        model_id="anthropic.claude-opus-5-5",
        pricing_input_per_1m=4.00,
        pricing_output_per_1m=20.00,
        use_case="Sensitive negotiations & dense multi-file replies",
        multimodal=False,
        reasoning_capable=True,
        provider="Anthropic",
    ),
    # Tier 16: Legacy - OpenAI
    BedrockModel(
        tier_order=16,
        tier_name="Legacy - OpenAI",
        display_name="OpenAI GPT-5.6 Sol",
        model_id="openai.gpt-5.6-sol",
        pricing_input_per_1m=4.00,
        pricing_output_per_1m=20.00,
        use_case="Legacy Sol tier",
        multimodal=False,
        reasoning_capable=True,
        provider="OpenAI",
    ),
    # Tier 17: Legacy - OpenAI
    BedrockModel(
        tier_order=17,
        tier_name="Legacy - OpenAI",
        display_name="OpenAI GPT 5.5",
        model_id="openai.gpt-5.5",
        pricing_input_per_1m=5.00,
        pricing_output_per_1m=30.00,
        use_case="Legacy GPT-5.5 reasoning",
        multimodal=False,
        reasoning_capable=True,
        provider="OpenAI",
    ),
    # Tier 18: Flagship - OpenAI
    BedrockModel(
        tier_order=18,
        tier_name="Flagship - OpenAI",
        display_name="OpenAI GPT-6.2 Astra",
        model_id="openai.gpt-6.2-astra",
        pricing_input_per_1m=8.00,
        pricing_output_per_1m=40.00,
        use_case="Top OpenAI flagship — complex contracts & audits",
        multimodal=False,
        reasoning_capable=True,
        provider="OpenAI",
    ),
    # Tier 19: Flagship - OpenAI
    BedrockModel(
        tier_order=19,
        tier_name="Flagship - OpenAI",
        display_name="OpenAI GPT-6 Astra",
        model_id="openai.gpt-6-astra",
        pricing_input_per_1m=10.00,
        pricing_output_per_1m=50.00,
        use_case="Previous Astra flagship",
        multimodal=False,
        reasoning_capable=True,
        provider="OpenAI",
    ),
    # Tier 20: Flagship
    BedrockModel(
        tier_order=20,
        tier_name="Flagship",
        display_name="Anthropic Claude Fable 5.1",
        model_id="anthropic.claude-fable-5-1",
        pricing_input_per_1m=10.00,
        pricing_output_per_1m=50.00,
        use_case="Deep reasoning over large document sets",
        multimodal=False,
        reasoning_capable=True,
        provider="Anthropic",
    ),
    # Tier 21: Flagship
    BedrockModel(
        tier_order=21,
        tier_name="Flagship",
        display_name="Anthropic Claude Fable 5.2",
        model_id="anthropic.claude-fable-5-2",
        pricing_input_per_1m=10.00,
        pricing_output_per_1m=50.00,
        use_case="Top Anthropic flagship — maximum reasoning depth",
        multimodal=False,
        reasoning_capable=True,
        provider="Anthropic",
    ),
]

# Default model (OpenAI GPT-6.2 Sol)
DEFAULT_MODEL_ID = "openai.gpt-6.2-sol"

def get_model_by_id(model_id: str) -> BedrockModel | None:
    """Retrieve a model from the catalog by ID."""
    for model in MODELS_CATALOG:
        if model.model_id == model_id:
            return model
    return None

def get_all_models() -> list[BedrockModel]:
    """Return all models in catalog order."""
    return MODELS_CATALOG

def get_openai_models() -> list[BedrockModel]:
    """Return only OpenAI models, prioritized at top."""
    return [m for m in MODELS_CATALOG if m.provider == "OpenAI"]

def get_models_by_tier(tier_name: str) -> list[BedrockModel]:
    """Return models for a specific tier."""
    return [m for m in MODELS_CATALOG if m.tier_name == tier_name]

def get_multimodal_models() -> list[BedrockModel]:
    """Return only models that support multimodal input (images, PDFs)."""
    return [m for m in MODELS_CATALOG if m.multimodal]

def get_reasoning_models() -> list[BedrockModel]:
    """Return only models with advanced reasoning capabilities."""
    return [m for m in MODELS_CATALOG if m.reasoning_capable]
