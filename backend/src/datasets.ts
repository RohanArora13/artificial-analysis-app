export type Tier = "free" | "pro" | "commercial";
const TIERS: Tier[] = ["free", "pro", "commercial"];

export function parseTier(value: unknown): Tier | null {
  return TIERS.find((tier) => tier === value) ?? null;
}

/** How to read a dataset with one tool. */
export interface Source {
  tool: string;
  /** The plan the tool needs. */
  tier: Tier;
  /**
   * Row fields to ask for, one call per group. The server cuts replies at 75,000
   * characters and a page of 200 models is three times that, so it takes several
   * calls that are joined by row id. Omit to read whole rows in one call.
   */
  groups?: string[][];
}

export interface Dataset {
  /** Public id, used in the URL and as the cache key. */
  id: string;
  /** Best plan first. */
  sources: Source[];
  modality?: string;
}

const evaluations = (...names: string[]) => names.map((name) => `evaluations.${name}`);

const MODEL_GROUPS = [
  [
    "name",
    "slug",
    "release_date",
    "model_creator.name",
    "model_creator.color",
    ...evaluations("artificial_analysis_intelligence_index"),
    "artificial_analysis_intelligence_index_cost.cost_per_task.total_cost",
  ],
  [
    "pricing.price_1m_input_tokens",
    "pricing.price_1m_output_tokens",
    "pricing.price_1m_cache_hit_tokens",
    "pricing.price_1m_cache_write_tokens",
    "performance_v3.mean_output_tokens_per_second",
    "performance_v3.mean_time_to_first_token_seconds",
    "performance_v3.mean_time_to_first_answer_token_seconds",
  ],
  evaluations(
    "artificial_analysis_finance_and_accounting_index",
    "artificial_analysis_strategy_and_ops_index",
    "artificial_analysis_legal_index",
    "artificial_analysis_healthcare_and_medical_index",
    "artificial_analysis_engineering_index",
    "artificial_analysis_economics_index",
  ),
];

/** Pro only. */
const BENCHMARK_GROUPS = [
  ["context_window_tokens", ...evaluations("hle", "hle_diamond", "gpqa_diamond", "scicode", "critpt", "critpt_v2")],
  evaluations("aa_lcr", "ifbench", "mmmu_pro", "tau_banking", "terminalbench_v4_1", "terminalbench_science", "gdp_pdf"),
  evaluations("gdpval_aa_elo", "aa_briefcase_elo", "automationbench_aa", "itbench_aa", "frontiercode_v2_0", "frontierphysics"),
  evaluations("aa_omniscience_index", "aa_omniscience_accuracy", "aa_omniscience_non_hallucination_rate", "healthbench"),
];

const media = (id: string, modality = id): Dataset => ({
  id: `media/${id}`,
  // Every plan can call the free tool, and it has all the fields the app shows.
  sources: [{ tool: "aa_media_rankings_free", tier: "free" }],
  modality,
});

export const DATASETS: Dataset[] = [
  // First, because its reply tells us which plan the key is on.
  {
    id: "models",
    sources: [
      { tool: "aa_language_models", tier: "pro", groups: [...MODEL_GROUPS, ...BENCHMARK_GROUPS] },
      { tool: "aa_language_models_free", tier: "free", groups: MODEL_GROUPS },
    ],
  },
  media("text-to-image"),
  media("image-editing"),
  media("text-to-video"),
  media("image-to-video"),
  media("text-to-video-audio"),
  media("image-to-video-audio"),
  media("text-to-speech"),
  media("speech-to-speech"),
  media("speech-to-text"),
  media("music-instrumental", "music/instrumental"),
  media("music-with-vocals", "music/with-vocals"),
  {
    id: "providers",
    sources: [
      {
        tool: "aa_language_providers",
        tier: "commercial",
        groups: [
          [
            "name",
            "models.id",
            "models.name",
            "models.endpoint_label",
            "models.pricing.price_1m_input_tokens",
            "models.pricing.price_1m_output_tokens",
            "models.performance_v3.mean_output_tokens_per_second",
            "models.performance_v3.mean_time_to_first_token_seconds",
          ],
        ],
      },
    ],
  },
];

/** The best source a plan can use. */
export function sourceFor(dataset: Dataset, tier: Tier): Source | undefined {
  return dataset.sources.find((source) => TIERS.indexOf(source.tier) <= TIERS.indexOf(tier));
}
