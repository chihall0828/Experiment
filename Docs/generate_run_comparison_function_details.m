function generate_run_comparison_function_details()
%GENERATE_RUN_COMPARISON_FUNCTION_DETAILS Build the detailed Live Script.

doc_dir = fileparts(mfilename('fullpath'));
source_file = fullfile(doc_dir, 'run_comparison_function_details.m');
mlx_file = fullfile(doc_dir, 'run_comparison_function_details.mlx');
pdf_file = fullfile(doc_dir, 'run_comparison_function_details.pdf');

if exist(mlx_file, 'file')
    delete(mlx_file);
end
if exist(pdf_file, 'file')
    delete(pdf_file);
end

matlab.internal.liveeditor.openAndSave(source_file, mlx_file);
[rich_document, cleanup_document] = matlab.internal.liveeditor.LiveEditorUtilities.openAndExecute(mlx_file); %#ok<ASGLU>
matlab.internal.liveeditor.LiveEditorUtilities.save(rich_document, mlx_file);
clear rich_document cleanup_document

export( ...
    mlx_file, ...
    pdf_file, ...
    Run=true, ...
    HideCode=false, ...
    OpenExportedFile=false, ...
    PageSize="A4", ...
    Orientation="Portrait", ...
    Margins=[36 36 36 36], ...
    FigureResolution=180);

fprintf('Live Script saved: %s\n', mlx_file);
fprintf('PDF saved: %s\n', pdf_file);
end
