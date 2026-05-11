const RESIDENTIAL_STAGES = (:residential, :commercial, :employment, :developers, :io)
const COMMERCIAL_STAGES  = (:commercial,  :employment, :developers, :io)
const EMPLOYMENT_STAGES  = (:employment,  :developers, :io)

function step!(state::ModelState)
    agriculture_phase!(state)
    if state.params.stage in RESIDENTIAL_STAGES
        residential_phase!(state)
    end
    if state.params.stage in COMMERCIAL_STAGES
        commercial_phase!(state)
    end
    if state.params.stage in EMPLOYMENT_STAGES
        labor_market_phase!(state)
    end
    collect_stage_metrics!(state)
    state.tick += 1
end
