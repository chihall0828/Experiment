function [est_prm, bias, biasmode, satcomb_mode] = apply_main_mix_overrides(est_prm, bias, biasmode, satcomb_mode, overrides)
%APPLY_MAIN_MIX_OVERRIDES Apply runner-provided settings after an INI script.

if ~isstruct(overrides)
    return
end

if isfield(overrides, 'est_prm')
    est_prm = mergeStruct(est_prm, overrides.est_prm);
end

if isfield(overrides, 'bias')
    bias = overrides.bias(:);
end

if isfield(overrides, 'biasmode')
    biasmode = overrides.biasmode;
end

if isfield(overrides, 'satcomb_mode')
    satcomb_mode = overrides.satcomb_mode;
end
end

function out = mergeStruct(out, overrides)
names = fieldnames(overrides);

for i = 1:numel(names)
    name = names{i};
    value = overrides.(name);

    if isstruct(value) && isfield(out, name) && isstruct(out.(name))
        out.(name) = mergeStruct(out.(name), value);
    else
        out.(name) = value;
    end
end
end
