using UrbanABM

function check(label, cond)
    println("  $(cond ? "PASS" : "FAIL"): $label")
    cond
end

params = StageModelParams(stage = :residential, width = 40, height = 40, seed = 42)
state  = init_stage_model(params)

for _ in 1:10
    step!(state)
end

println("\n=== Stage 2 Diagnostics (tick $(state.tick)) ===")
println("  base_wage=$(params.base_wage), reservation_ratio=$(params.reservation_wage_ratio), commute=$(params.commute_cost_per_block)")

res_lots  = filter(l -> l.land_use == :residential, state.lots)
farm_lots = filter(l -> l.land_use == :farm,        state.lots)
n_res     = length(res_lots)
n_farm    = length(farm_lots)

println("  Residential lots: $n_res")
println("  Farm lots:        $n_farm")

if n_res > 0
    mean_res_dist = sum(l.distance_to_market for l in res_lots) / n_res
    max_res_dist  = maximum(l.distance_to_market for l in res_lots)
    mean_res_rent = sum(l.land_rent for l in res_lots) / n_res
    println("  Mean res dist:  $(round(mean_res_dist, digits=2))")
    println("  Max  res dist:  $(round(max_res_dist,  digits=2))  (residential radius)")
    println("  Mean res rent:  $(round(mean_res_rent, digits=2))")
end

println("\nCriteria:")
results = [
    check("residential lots exist (Stage 2 active)",
          n_res > 0),
    check("residential lots closer to market than mean farm distance",
          n_res > 0 && n_farm > 0 &&
          (sum(l.distance_to_market for l in res_lots) / n_res) <
          (sum(l.distance_to_market for l in farm_lots) / n_farm)),
    check("residential land_rent > 0 for all residential lots",
          n_res > 0 && all(l.land_rent > 0.0 for l in res_lots)),
    check("residential bid falls with distance (negative slope)",
          let dists = [l.distance_to_market for l in res_lots],
              rents = [l.land_rent for l in res_lots],
              n = length(res_lots)
              if n < 2
                  false
              else
                  mean_d = sum(dists) / n; mean_r = sum(rents) / n
                  cov   = sum((dists[i] - mean_d) * (rents[i] - mean_r) for i in 1:n) / n
                  var_d = sum((d - mean_d)^2 for d in dists) / n
                  slope = var_d > 0.0 ? cov / var_d : 0.0
                  slope < 0.0
              end
          end),
    check("no residential lot has lower rent than its agricultural bid",
          all(l.land_rent >= l.residential_rent * 0.99 for l in res_lots)),
    check("no NaN/Inf values in any lot",
          !any(isnan(l.land_rent) || isinf(l.land_rent) ||
               isnan(l.residential_rent) || isinf(l.residential_rent)
               for l in state.lots)),
]

println(all(results) ? "\n✓ All criteria PASSED" : "\n✗ Some criteria FAILED")

mkpath("outputs/diagnostics")
write_lot_csv(state,           "outputs/diagnostics/stage2_lots.csv")
write_stage_metrics_csv(state, "outputs/diagnostics/stage2_metrics.csv")
println("\nOutputs written to outputs/diagnostics/")
