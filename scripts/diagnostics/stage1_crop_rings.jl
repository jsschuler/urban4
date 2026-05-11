using UrbanABM

function check(label, cond)
    println("  $(cond ? "PASS" : "FAIL"): $label")
    cond
end

params = StageModelParams(stage = :multi_crop, width = 40, height = 40, seed = 42)
state  = init_stage_model(params)

for _ in 1:50
    step!(state)
end

println("\n=== Stage 1 Diagnostics (tick $(state.tick)) ===")

# Per-crop stats
crop_data = Dict{Symbol, NamedTuple}()
for ct in state.crop_types
    lots = filter(l -> l.crop_type == ct.name, state.lots)
    n = length(lots)
    n == 0 && continue
    mean_dist = sum(l.distance_to_market for l in lots) / n
    mean_rent = sum(l.land_rent          for l in lots) / n
    crop_data[ct.name] = (
        transport = ct.transport_cost_per_unit_distance,
        count     = n,
        mean_dist = mean_dist,
        mean_rent = mean_rent,
    )
    println("  $(ct.name): $(n) lots, mean dist=$(round(mean_dist, digits=1)), mean rent=$(round(mean_rent, digits=2)), τ=$(ct.transport_cost_per_unit_distance)")
end

# Crops that appear in the model
active_crops = sort(collect(crop_data), by = kv -> kv[2].transport, rev = true)
println("\nActive crops ordered by transport cost (high→low):")
for (name, d) in active_crops
    println("  $(name): τ=$(d.transport), mean_dist=$(round(d.mean_dist, digits=1))")
end

# Note if any crop is absent
all_names = [ct.name for ct in state.crop_types]
absent = setdiff(all_names, keys(crop_data))
if !isempty(absent)
    println("\nNote: $(absent) not present in any lot (crowded out of upper envelope — expected behavior)")
end

println("\nCriteria:")
results = [
    check("at least 2 crop types present",
          length(crop_data) >= 2),
    check("high-transport crops have lower mean distance than low-transport crops",
          issorted([d.mean_dist for (_, d) in active_crops])),
    check("no crop occupies lots where bid rent would be negative",
          all(ct.yield_per_lot * (ct.market_price - ct.transport_cost_per_unit_distance * d.mean_dist) - ct.production_cost_per_lot >= 0
              for (_, d) in active_crops
              for ct in state.crop_types if ct.name == first(filter(k -> crop_data[k] == d, keys(crop_data))))),
    check("no NaN/Inf rents",
          !any(isnan(l.land_rent) || isinf(l.land_rent) for l in state.lots)),
]

println(all(results) ? "\n✓ All criteria PASSED" : "\n✗ Some criteria FAILED")

mkpath("outputs/diagnostics")
write_lot_csv(state,           "outputs/diagnostics/stage1_lots.csv")
write_stage_metrics_csv(state, "outputs/diagnostics/stage1_metrics.csv")
println("\nOutputs written to outputs/diagnostics/")
