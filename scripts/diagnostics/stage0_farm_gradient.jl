using UrbanABM

function check(label, cond)
    println("  $(cond ? "PASS" : "FAIL"): $label")
    cond
end

params = StageModelParams(stage = :farms, width = 40, height = 40, seed = 42)
state  = init_stage_model(params)

for _ in 1:100
    step!(state)
end

mkpath("outputs/diagnostics")
mkpath("outputs/blender")
write_lot_csv(state,           "outputs/diagnostics/stage0_lots.csv")
write_stage_metrics_csv(state, "outputs/diagnostics/stage0_metrics.csv")
export_blender_state(state,    "outputs/blender/stage0_state.json")

println("\n=== Stage 0 Diagnostics (tick $(state.tick)) ===")

farm_lots = filter(l -> l.land_use == :farm, state.lots)
m = last(state.metrics_history)

println("Farm lots:              $(m.farm_count)")
println("Rent-distance slope:    $(round(m.land_rent_distance_slope, digits=4))")
println("Rent-distance corr:     $(round(m.land_rent_distance_correlation, digits=4))")
println("Mean land rent:         $(round(m.mean_land_rent, digits=3))")
println("Max land rent:          $(round(m.max_land_rent, digits=3))")
println("Total agri output:      $(round(m.total_agricultural_output, digits=1))")

central    = filter(l -> l.distance_to_market < 5,  farm_lots)
peripheral = filter(l -> l.distance_to_market > 15, farm_lots)
mean_c = isempty(central)    ? 0.0 : sum(l.land_rent for l in central)    / length(central)
mean_p = isempty(peripheral) ? 0.0 : sum(l.land_rent for l in peripheral) / length(peripheral)
println("Mean rent (d<5):        $(round(mean_c, digits=3))")
println("Mean rent (d>15):       $(round(mean_p, digits=3))")

nan_rents    = count(l -> isnan(l.land_rent) || isinf(l.land_rent), farm_lots)
neg_surplus  = count(l -> l.farm_surplus < 0.0, farm_lots)

println("\nCriteria:")
results = [
    check("slope < 0",                      m.land_rent_distance_slope < 0),
    check("correlation < 0",                m.land_rent_distance_correlation < 0),
    check("central rent > peripheral rent", mean_c > mean_p),
    check("no NaN/Inf rents",              nan_rents == 0),
    check("no negative farm surplus",       neg_surplus == 0),
    check("farm count > 0",                 m.farm_count > 0),
]

println(all(results) ? "\n✓ All criteria PASSED" : "\n✗ Some criteria FAILED")
