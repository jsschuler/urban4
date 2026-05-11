function _commercial_access_bonus(lot::Lot, com_lots::Vector{Lot}, params::StageModelParams)
    acc = 0.0
    for c in com_lots
        d = _lot_distance(lot.x, lot.y, c.x, c.y, params.distance_metric)
        acc += params.commercial_access_weight / (1.0 + params.consumer_access_decay * d)
    end
    acc
end

function _residential_bid(lot::Lot, com_lots::Vector{Lot}, params::StageModelParams)
    base = params.base_wage * (1.0 - params.reservation_wage_ratio) -
           params.commute_cost_per_block * lot.distance_to_market
    base + _commercial_access_bonus(lot, com_lots, params)
end

function residential_phase!(state::ModelState)
    params   = state.params
    α        = params.land_use_adjustment_rate
    com_lots = filter(l -> l.land_use == :commercial, state.lots)

    # Recompute bid surface for every lot (commercial access bonus changes as city grows)
    for lot in state.lots
        lot.land_use == :central_market && continue
        lot.residential_rent = max(0.0, _residential_bid(lot, com_lots, params))
    end

    # Ratchet land_rent on already-residential lots toward current residential bid.
    for lot in state.lots
        lot.land_use == :residential || continue
        lot.land_rent = (1.0 - α) * lot.land_rent + α * lot.residential_rent
    end

    # Natural reproduction: population grows each tick
    state.population = max(state.population + 1,
                           ceil(Int, state.population * (1.0 + params.birth_rate)))

    # House unhoused households: convert the highest-bid available lots up to demand
    n_res  = count(l -> l.land_use == :residential, state.lots)
    demand = state.population - n_res
    demand <= 0 && return

    # Residential can convert farm, empty, or commercial where it outbids the current use
    candidates = filter(l -> l.land_use in (:farm, :empty, :commercial) &&
                             l.residential_rent > l.land_rent, state.lots)
    sort!(candidates, by = l -> -l.residential_rent)

    for lot in candidates[1:min(demand, length(candidates))]
        lot.land_use == :farm && delete!(state.farms, lot.id)
        lot.land_use        = :residential
        lot.land_rent       = (1.0 - α) * lot.land_rent + α * lot.residential_rent
        lot.crop_type       = nothing
        lot.farm_surplus    = 0.0
        lot.commercial_rent = 0.0
        lot.shop_wage       = 0.0
        lot.employment_bonus = 0.0
        lot.occupant_id     = nothing
    end
end
