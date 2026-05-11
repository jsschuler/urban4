function commercial_phase!(state::ModelState)
    params = state.params
    λ = params.consumer_access_decay
    β = params.commercial_bid_share

    res_lots = filter(l -> l.land_use == :residential, state.lots)
    n_res = length(res_lots)

    if n_res == 0
        for lot in state.lots
            lot.consumer_access = 0.0
            lot.commercial_rent = 0.0
        end
        return
    end

    # Raw gravitational access: Σ_h income_h / (1 + λ * d(x, h))
    raw = Vector{Float64}(undef, length(state.lots))
    for (i, lot) in enumerate(state.lots)
        if lot.land_use == :central_market
            raw[i] = 0.0
            continue
        end
        acc = 0.0
        for rl in res_lots
            d = _lot_distance(lot.x, lot.y, rl.x, rl.y, params.distance_metric)
            acc += params.base_wage / (1.0 + λ * d)
        end
        raw[i] = acc
    end

    # Store raw gravitational access and compute commercial bid directly
    for (i, lot) in enumerate(state.lots)
        lot.consumer_access = raw[i]
        lot.commercial_rent = β * raw[i]
    end

    # Land-use arbitration with adjustment friction.
    # Each lot type manages its own land_rent: commercial ratchets toward commercial_rent,
    # residential toward residential_rent (in residential_phase). This prevents same-tick
    # oscillation at the boundary — a lot only flips once the smoothed rent is exceeded.
    α = params.land_use_adjustment_rate
    for lot in state.lots
        lot.land_use == :central_market && continue
        # Residential manages its own rent in residential_phase; don't touch it here.
        if lot.land_use == :residential
            continue
        end
        if lot.commercial_rent > lot.land_rent && lot.commercial_rent > 0.0
            lot.land_use == :farm && delete!(state.farms, lot.id)
            lot.land_use         = :commercial
            lot.land_rent        = (1.0 - α) * lot.land_rent + α * lot.commercial_rent
            lot.crop_type        = nothing
            lot.farm_surplus     = 0.0
            lot.employment_bonus = 0.0
            lot.occupant_id      = nothing
        elseif lot.land_use == :commercial
            # Already commercial but bid unchanged — keep ratcheting rent toward current bid.
            lot.land_rent = (1.0 - α) * lot.land_rent + α * lot.commercial_rent
        end
    end
end
