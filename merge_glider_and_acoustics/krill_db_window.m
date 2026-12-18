function win = krill_db_window(pair)
% KRILL_DB_WINDOW  Krill dB-difference window [min max] for a frequency pair.
%
%   win = krill_db_window([125 67.5])   % [high low] kHz, order-insensitive
%
% One place for the krill identification windows, Sv(high) - Sv(low) in dB,
% used by merge_glider_acoustics (dB-difference histogram) and glider_qc
% (krill?/bubbles? labels). Returns [] with a warning when no window is set.
%
%   AZFP  125 - 67.5 kHz : -3.4 to 8.98 dB. Reiss et al. 2021, Front. Mar.
%         Sci. 8:604043, from SDWBA predictions for 10-65 mm krill
%         (orientation N(-20, 28) deg). Applied with MVBS < -80 dB set to 0.
%         Adopted by Anthony 2026-12-18.
%   Nortek 120 - 70 kHz  : PLACEHOLDER, not yet defined. Fill in once the
%         window is derived (SDWBA for the Nortek frequencies and the
%         Copacabana LFD), then cite the source here.

NORTEK_120_70 = [];   % <-- placeholder: set to [min max] dB when defined

pair = sort(double(pair(:)'), 'descend');
if numel(pair) ~= 2
    error('krill_db_window:pair', 'Give two frequencies in kHz, e.g. [125 67.5].');
end
near = @(a, b) all(abs(pair - [a b]) < 0.6);   % 67 or 67.5, 125 or 124.x
if near(125, 67.5)
    win = [-3.4 8.98];
elseif near(120, 70)
    win = NORTEK_120_70;
    if isempty(win)
        warning('krill_db_window:placeholder', ...
            'No krill window set for 120-70 kHz yet (placeholder in krill_db_window.m).');
    end
else
    win = [];
    warning('krill_db_window:unknown', 'No krill window defined for %g-%g kHz.', pair);
end
end
