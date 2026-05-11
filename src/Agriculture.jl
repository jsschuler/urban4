function _bid_rent(crop::CropType, distance::Float64)
    crop.yield_per_lot * (crop.market_price - crop.transport_cost_per_unit_distance * distance) -
    crop.production_cost_per_lot
end

function _best_crop_bid(lot::Lot, crop_types::Vector{CropType})
    best_rent = 0.0
    best_crop = nothing
    for c in crop_types
        r = _bid_rent(c, lot.distance_to_market)
        if r > best_rent
            best_rent = r
            best_crop = c
        end
    end
    return best_rent, best_crop
end

function agriculture_phase!(state::ModelState)
    alpha = state.params.agricultural_rent_adjustment_rate
    new_farms = Dict{Int, Farm}()

    for lot in state.lots
        lot.land_use == :central_market && continue
        lot.land_use == :residential    && continue
        lot.land_use == :commercial     && continue

        max_bid, best_crop = _best_crop_bid(lot, state.crop_types)

        if max_bid > 0.0 && best_crop !== nothing
            new_rent = if alpha >= 1.0
                max_bid
            else
                (1.0 - alpha) * lot.land_rent + alpha * max_bid
            end

            lot.land_rent  = new_rent
            lot.land_use   = :farm
            lot.crop_type  = best_crop.name
            lot.farm_surplus = max_bid   # bid rent = gross surplus before paying rent

            revenue       = best_crop.yield_per_lot * best_crop.market_price
            transport_cost = best_crop.yield_per_lot *
                             best_crop.transport_cost_per_unit_distance *
                             lot.distance_to_market
            production_cost = best_crop.production_cost_per_lot

            farm = Farm(
                lot.id,            # use lot_id as farm_id for stability
                lot.id,
                best_crop.name,
                best_crop.yield_per_lot,
                revenue,
                transport_cost,
                production_cost,
                new_rent,          # land_rent_paid
                max_bid,           # surplus = bid rent
            )
            new_farms[lot.id] = farm
            lot.occupant_id = lot.id
        else
            new_rent = alpha >= 1.0 ? 0.0 : (1.0 - alpha) * lot.land_rent
            lot.land_rent    = new_rent
            lot.land_use     = :empty
            lot.crop_type    = nothing
            lot.farm_surplus = 0.0
            lot.occupant_id  = nothing
        end
    end

    state.farms = new_farms
end
