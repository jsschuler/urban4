using UrbanABM

function check(label, cond)
    println("  $(cond ? "PASS" : "FAIL"): $label")
    cond
end

params = StageModelParams(stage = :employment, width = 40, height = 40, seed = 42,
                          initial_population = 200, birth_rate = 0.0)
state  = init_stage_model(params)

for _ in 1:20
    step!(state)
end

println("\n=== Stage 4 Diagnostics (tick $(state.tick)) ===")
println("  base_wage=$(params.base_wage)  outside_wage=$(params.reservation_wage_ratio*params.base_wage)  labor_share=$(params.labor_share_of_profit)")

res_lots = filter(l -> l.land_use == :residential, state.lots)
com_lots = filter(l -> l.land_use == :commercial,  state.lots)
n_res    = length(res_lots)
n_com    = length(com_lots)

employed  = filter(l -> l.employment_bonus > 0.0, res_lots)
n_emp     = length(employed)
emp_rate  = n_res > 0 ? n_emp / n_res : 0.0

hiring_shops = filter(l -> l.shop_wage > 0.0, com_lots)
mean_sw   = isempty(hiring_shops) ? 0.0 : sum(l.shop_wage for l in hiring_shops) / length(hiring_shops)
mean_hh   = n_res > 0 ? sum(params.base_wage + l.employment_bonus for l in res_lots) / n_res : params.base_wage

println("  Residential lots: $n_res  |  Commercial lots: $n_com")
println("  Employed workers: $n_emp  ($(round(100*emp_rate, digits=1))%)")
println("  Mean shop wage:   $(round(mean_sw, digits=2))")
println("  Mean hh income:   $(round(mean_hh, digits=2))  (base=$(params.base_wage))")

if n_emp > 0
    bonuses = [l.employment_bonus for l in employed]
    println("  Employment bonus range: $(round(minimum(bonuses), digits=2)) – $(round(maximum(bonuses), digits=2))")
end

# Check income stability over last 10 ticks
incomes = [m.mean_household_income for m in state.metrics_history[max(1,end-9):end]]
income_range = maximum(incomes) - minimum(incomes)

println("\nCriteria:")
results = [
    check("employment is active (some workers employed)",
          emp_rate > 0.0),
    check("mean household income > base_wage (bonus exists)",
          mean_hh > params.base_wage),
    check("mean household income ≤ 2x base_wage (not explosive)",
          mean_hh ≤ 2.0 * params.base_wage),
    check("shop wages positive for hiring shops",
          !isempty(hiring_shops) && all(l.shop_wage > 0.0 for l in hiring_shops)),
    check("residential lots still exist (outside option prevents full collapse)",
          n_res > 0),
    check("household income is stable (range < 2.0 in last 10 ticks)",
          income_range < 2.0),
    check("no NaN/Inf in employment fields",
          !any(isnan(l.employment_bonus) || isinf(l.employment_bonus) ||
               isnan(l.shop_wage) || isinf(l.shop_wage) for l in state.lots)),
]

println(all(results) ? "\n✓ All criteria PASSED" : "\n✗ Some criteria FAILED")

mkpath("outputs/diagnostics")
write_lot_csv(state,           "outputs/diagnostics/stage4_lots.csv")
write_stage_metrics_csv(state, "outputs/diagnostics/stage4_metrics.csv")
println("\nOutputs written to outputs/diagnostics/")
