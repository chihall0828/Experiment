function result = run_all(repo_root, run_output_root, mode)
%RUN_ALL Unified MATLAB entry point for the fail-closed R42 workflow.
%
% result = run_all(repo_root, run_output_root, "validate-existing")
% independently checks the historical R42 CSVs and writes MATLAB-only
% validation tables into an already-created, new Python audit run.
%
% result = run_all(repo_root, run_output_root, "regenerate") first applies
% the mandatory provenance gate.  Regeneration is refused while the canonical
% Relative input/hash or common ENU origin is unresolved.  Existing Data files
% are never modified by this entry point.

narginchk(2, 3);
if nargin < 3
    mode = "validate-existing";
end

repo_root = char(string(repo_root));
run_output_root = char(string(run_output_root));
mode = lower(string(mode));

this_dir = fileparts(mfilename('fullpath'));
config_path = fullfile(this_dir, 'config', 'r42_rebuild_config.json');
if ~isfile(config_path)
    error('run_all:MissingConfig', 'Configuration does not exist: %s', config_path);
end
if ~isfolder(repo_root)
    error('run_all:MissingRepository', 'Repository does not exist: %s', repo_root);
end
if ~isfolder(run_output_root)
    error('run_all:MissingRunOutput', ...
        ['The Python audit must create a new timestamp+SHA run first. ' ...
         'Run output does not exist: %s'], run_output_root);
end

config = jsondecode(fileread(config_path));
addpath(fullfile(this_dir, 'matlab'));

switch mode
    case "validate-existing"
        result = validate_existing_r42(repo_root, run_output_root);
    case "regenerate"
        blockers = strings(0, 1);
        if isempty(config.input_files.canonical_relative_position_csv)
            blockers(end + 1) = "canonical_relative_position_csv is null"; %#ok<AGROW>
        end
        if isempty(config.input_files.canonical_relative_sha256)
            blockers(end + 1) = "canonical_relative_sha256 is null"; %#ok<AGROW>
        end
        if isempty(config.coordinate_definition.common_enu_origin_ecef_m)
            blockers(end + 1) = "common_enu_origin_ecef_m is null"; %#ok<AGROW>
        end
        if ~isempty(blockers)
            error('run_all:IntegrityGateBlocked', ...
                ['R42 regeneration is blocked. Resolve these fields without ' ...
                 'inference: %s'], strjoin(blockers, '; '));
        end
        error('run_all:RegenerationAdapterPending', ...
            ['Mandatory provenance fields are populated, but the immutable-output ' ...
             'adapter must be reviewed before Main_mix is executed. No Data file ' ...
             'has been written.']);
    otherwise
        error('run_all:UnknownMode', ...
            'mode must be "validate-existing" or "regenerate".');
end
end
