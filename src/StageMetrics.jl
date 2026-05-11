function _distance_stats(dists::Vector{Float64}, vals::Vector{Float64})
    n = length(dists)
    n < 2 && return (0.0, 0.0)
    mean_d = sum(dists) / n
    mean_v = sum(vals)  / n
    cov   = sum((dists[i] - mean_d) * (vals[i] - mean_v) for i in 1:n) / n
    var_d = sum((d - mean_d)^2 for d in dists) / n
    var_v = sum((v - mean_v)^2 for v in vals)  / n
    slope = var_d > 0.0 ? cov / var_d : 0.0
    corr  = (var_d > 0.0 && var_v > 0.0) ? cov / sqrt(var_d * var_v) : 0.0
    slope, corr
end

function _rent_distance_stats(state::ModelState)
    farm_lots = filter(l -> l.land_use == :farm, state.lots)
    isempty(farm_lots) && return (0.0, 0.0)
    _distance_stats(
        [l.distance_to_market for l in farm_lots],
        [l.land_rent           for l in farm_lots],
    )
end

function _res_distance_stats(state::ModelState)
    res_lots = filter(l -> l.land_use == :residential, state.lots)
    isempty(res_lots) && return (0.0, 0.0)
    _distance_stats(
        [l.distance_to_market for l in res_lots],
        [l.land_rent           for l in res_lots],
    )
end

function _com_distance_stats(state::ModelState)
    com_lots = filter(l -> l.land_use == :commercial, state.lots)
    isempty(com_lots) && return (0.0, 0.0, 0.0)
    dists = [l.distance_to_market for l in com_lots]
    rents = [l.land_rent           for l in com_lots]
    accs  = [l.consumer_access     for l in com_lots]
    rent_slope, rent_corr = _distance_stats(dists, rents)
    acc_slope, _          = _distance_stats(dists, accs)
    rent_slope, rent_corr, acc_slope
end

function collect_stage_metrics!(state::ModelState)
    params    = state.params
    farm_lots = filter(l -> l.land_use == :farm, state.lots)
    n_farms   = length(farm_lots)
    n_occ     = count(l -> l.occupant_id !== nothing, farm_lots)

    mean_rent    = n_farms > 0 ? sum(l.land_rent    for l in farm_lots) / n_farms : 0.0
    max_rent     = n_farms > 0 ? maximum(l.land_rent for l in farm_lots)           : 0.0
    mean_surplus = n_farms > 0 ? sum(l.farm_surplus for l in farm_lots) / n_farms : 0.0

    total_output    = isempty(state.farms) ? 0.0 : sum(f.output        for f in values(state.farms))
    total_transport = isempty(state.farms) ? 0.0 : sum(f.transport_cost for f in values(state.farms))

    slope, corr = _rent_distance_stats(state)

    res_lots      = filter(l -> l.land_use == :residential, state.lots)
    n_res         = length(res_lots)
    mean_res_rent = n_res > 0 ? sum(l.land_rent for l in res_lots) / n_res : 0.0
    res_radius    = n_res > 0 ? maximum(l.distance_to_market for l in res_lots) : 0.0
    res_slope, res_corr = _res_distance_stats(state)

    com_lots      = filter(l -> l.land_use == :commercial, state.lots)
    n_com         = length(com_lots)
    mean_com_rent = n_com > 0 ? sum(l.land_rent for l in com_lots) / n_com : 0.0
    com_slope, com_corr, acc_slope = _com_distance_stats(state)

    n_employed    = n_res > 0 ? count(l -> l.employment_bonus > 0.0, res_lots) : 0
    emp_rate      = n_res > 0 ? n_employed / n_res : 0.0
    hiring_shops  = filter(l -> l.shop_wage > 0.0, com_lots)
    mean_sw       = isempty(hiring_shops) ? 0.0 : sum(l.shop_wage for l in hiring_shops) / length(hiring_shops)
    mean_hh_inc   = n_res > 0 ? sum(params.base_wage + l.employment_bonus for l in res_lots) / n_res : params.base_wage

    push!(state.metrics_history, TickMetrics(
        state.tick,
        n_farms, n_occ,
        mean_rent, max_rent, mean_surplus,
        total_output, total_transport,
        corr, slope,
        state.population, n_res,
        mean_res_rent, res_slope, res_corr, res_radius,
        n_com, mean_com_rent,
        com_slope, com_corr, acc_slope,
        emp_rate, mean_sw, mean_hh_inc,
    ))
end

function _crop_stats(state::ModelState)
    stats = Dict{String, Any}()
    for ct in state.crop_types
        lots = filter(l -> l.crop_type == ct.name, state.lots)
        isempty(lots) && continue
        n = length(lots)
        stats[string(ct.name)] = Dict(
            "farm_count"    => n,
            "mean_distance" => sum(l.distance_to_market for l in lots) / n,
            "mean_rent"     => sum(l.land_rent          for l in lots) / n,
            "transport_cost_per_unit" => ct.transport_cost_per_unit_distance,
        )
    end

    active = sort(
        [(ct.transport_cost_per_unit_distance,
          get(get(stats, string(ct.name), Dict()), "mean_distance", 0.0))
         for ct in state.crop_types if haskey(stats, string(ct.name))],
        by = x -> x[1], rev = true,
    )
    rings_ordered = length(active) < 2 ||
                    issorted([d for (_, d) in active])

    stats, rings_ordered
end

function metrics_snapshot(state::ModelState)
    params    = state.params
    farm_lots = filter(l -> l.land_use == :farm, state.lots)
    n_farms   = length(farm_lots)
    n_occ     = count(l -> l.occupant_id !== nothing, farm_lots)

    mean_rent    = n_farms > 0 ? sum(l.land_rent    for l in farm_lots) / n_farms : 0.0
    max_rent     = n_farms > 0 ? maximum(l.land_rent for l in farm_lots)           : 0.0
    mean_surplus = n_farms > 0 ? sum(l.farm_surplus for l in farm_lots) / n_farms : 0.0

    total_output    = isempty(state.farms) ? 0.0 : sum(f.output        for f in values(state.farms))
    total_transport = isempty(state.farms) ? 0.0 : sum(f.transport_cost for f in values(state.farms))

    slope, corr = _rent_distance_stats(state)
    crop_stats, rings_ordered = _crop_stats(state)

    res_lots      = filter(l -> l.land_use == :residential, state.lots)
    n_res         = length(res_lots)
    mean_res_rent = n_res > 0 ? sum(l.land_rent for l in res_lots) / n_res : 0.0
    res_radius    = n_res > 0 ? maximum(l.distance_to_market for l in res_lots) : 0.0
    res_slope, res_corr = _res_distance_stats(state)

    com_lots      = filter(l -> l.land_use == :commercial, state.lots)
    n_com         = length(com_lots)
    mean_com_rent = n_com > 0 ? sum(l.land_rent for l in com_lots) / n_com : 0.0
    com_slope, com_corr, acc_slope = _com_distance_stats(state)

    n_employed   = n_res > 0 ? count(l -> l.employment_bonus > 0.0, res_lots) : 0
    emp_rate     = n_res > 0 ? n_employed / n_res : 0.0
    hiring_shops = filter(l -> l.shop_wage > 0.0, com_lots)
    mean_sw      = isempty(hiring_shops) ? 0.0 : sum(l.shop_wage for l in hiring_shops) / length(hiring_shops)
    mean_hh_inc  = n_res > 0 ? sum(params.base_wage + l.employment_bonus for l in res_lots) / n_res : params.base_wage

    Dict(
        "type"                              => "diagnostic_snapshot",
        "tick"                              => state.tick,
        "stage"                             => string(state.params.stage),
        "width"                             => state.params.width,
        "height"                            => state.params.height,
        "farm_count"                        => n_farms,
        "occupied_farm_lots"                => n_occ,
        "mean_land_rent"                    => mean_rent,
        "max_land_rent"                     => max_rent,
        "mean_farm_surplus"                 => mean_surplus,
        "total_agricultural_output"         => total_output,
        "total_agricultural_transport_cost" => total_transport,
        "land_rent_distance_correlation"    => corr,
        "land_rent_distance_slope"          => slope,
        "crop_stats"                        => crop_stats,
        "rings_ordered"                     => rings_ordered,
        "population"                        => state.population,
        "housed_households"                 => n_res,
        "mean_residential_rent"             => mean_res_rent,
        "residential_rent_distance_slope"   => res_slope,
        "residential_rent_distance_correlation" => res_corr,
        "residential_radius"                => res_radius,
        "shop_count"                        => n_com,
        "mean_commercial_rent"              => mean_com_rent,
        "commercial_rent_distance_slope"    => com_slope,
        "commercial_rent_distance_correlation" => com_corr,
        "consumer_access_distance_slope"    => acc_slope,
        "employment_rate"                   => emp_rate,
        "mean_shop_wage"                    => mean_sw,
        "mean_household_income"             => mean_hh_inc,
        "lots"                              => [lot_dict(l) for l in state.lots],
    )
end
