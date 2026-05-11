function labor_market_phase!(state::ModelState)
    params  = state.params
    β       = params.commercial_bid_share
    λ_comm  = params.commute_cost_per_block
    outside_wage = params.reservation_wage_ratio * params.base_wage

    com_lots = filter(l -> l.land_use == :commercial,  state.lots)
    res_lots = filter(l -> l.land_use == :residential, state.lots)

    # Reset bonuses and shop wages from previous tick
    for lot in res_lots;  lot.employment_bonus = 0.0; end
    for lot in com_lots;  lot.shop_wage        = 0.0; end

    isempty(com_lots) && return
    isempty(res_lots) && return

    # Each shop's wage budget.
    # consumer_access is raw gravitational access (Σ_h income_h / (1+λd)); divide by
    # n_res to get per-household access in units comparable to base_wage.
    # profit_margin = per_hh_access - outside_wholesale_cost (per-household input cost)
    n_hh = length(res_lots)
    for lot in com_lots
        per_hh = lot.consumer_access / max(n_hh, 1)
        margin  = per_hh - params.outside_wholesale_cost
        lot.shop_wage = max(0.0, margin * params.labor_share_of_profit)
    end

    hiring = filter(l -> l.shop_wage > outside_wage, com_lots)
    isempty(hiring) && return

    # Spatial matching: each residential lot picks the highest net-wage shop within reach.
    # Net wage = shop_wage - commute_cost * distance_to_shop.
    # Worker takes job only if net_wage > outside_wage (always true for outside_wage=0).
    for res in res_lots
        best_net = outside_wage   # floor
        for shop in hiring
            d = _lot_distance(res.x, res.y, shop.x, shop.y, params.distance_metric)
            net = shop.shop_wage - λ_comm * d
            net > best_net && (best_net = net)
        end
        # Employment bonus = net gain above outside_wage (may be zero if no reachable shop)
        res.employment_bonus = best_net > outside_wage ? best_net - outside_wage : 0.0
    end
end
