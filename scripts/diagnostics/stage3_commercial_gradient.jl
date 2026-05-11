using UrbanABM

function check(label, cond)
    println("  $(cond ? "PASS" : "FAIL"): $label")
    cond
end

# Use large initial_population to bypass growth phase and test commercial formation directly
params = StageModelParams(stage = :commercial, width = 40, height = 40, seed = 42,
                          initial_population = 200, birth_rate = 0.0)
state  = init_stage_model(params)

for _ in 1:10
    step!(state)
end

println("\n=== Stage 3 Diagnostics (tick $(state.tick)) ===")
println("  β=$(params.commercial_bid_share), λ=$(params.consumer_access_decay)")

com_lots = filter(l -> l.land_use == :commercial, state.lots)
res_lots = filter(l -> l.land_use == :residential, state.lots)
n_com = length(com_lots)
n_res = length(res_lots)

println("  Commercial lots: $n_com")
println("  Residential lots: $n_res")

if n_com > 0
    mean_com_dist = sum(l.distance_to_market for l in com_lots) / n_com
    mean_com_rent = sum(l.land_rent          for l in com_lots) / n_com
    mean_com_acc  = sum(l.consumer_access    for l in com_lots) / n_com
    println("  Mean commercial dist: $(round(mean_com_dist, digits=2))")
    println("  Mean commercial rent: $(round(mean_com_rent, digits=2))")
    println("  Mean commercial access: $(round(mean_com_acc, digits=2))")
end

println("\nAll lots — consumer_access range:")
accs = [l.consumer_access for l in state.lots if l.land_use != :central_market]
println("  min=$(round(minimum(accs), digits=3))  max=$(round(maximum(accs), digits=3))  mean=$(round(sum(accs)/length(accs), digits=3))")

println("\nCriteria:")
results = [
    check("commercial lots exist (Stage 3 active)",
          n_com > 0),
    check("commercial rent > 0 for all commercial lots",
          n_com > 0 && all(l.land_rent > 0.0 for l in com_lots)),
    check("residential lots still exist",
          n_res > 0),
    check("consumer_access finite and non-negative everywhere",
          all(isfinite(l.consumer_access) && l.consumer_access >= 0.0
              for l in state.lots)),
    check("commercial rents finite and bounded",
          n_com > 0 && all(isfinite(l.land_rent) && l.land_rent < 1e6
              for l in com_lots)),
    check("no NaN/Inf in any lot field",
          !any(isnan(l.land_rent) || isinf(l.land_rent) ||
               isnan(l.commercial_rent) || isinf(l.commercial_rent) ||
               isnan(l.consumer_access) || isinf(l.consumer_access)
               for l in state.lots)),
]

println(all(results) ? "\n✓ All criteria PASSED" : "\n✗ Some criteria FAILED")

mkpath("outputs/diagnostics")
write_lot_csv(state,           "outputs/diagnostics/stage3_lots.csv")
write_stage_metrics_csv(state, "outputs/diagnostics/stage3_metrics.csv")
println("\nOutputs written to outputs/diagnostics/")
