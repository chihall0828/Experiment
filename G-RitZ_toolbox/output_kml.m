function output_kml(file, data, track_color, point_color)

% [Syntax]
% output_kml(file, data)
% output_kml(file, data, track_color, point_color)
%
% [Argin]
% file   : KMLファイル名
% data   : (nx9配列) Y, M, D, H, M, S, Lat, Lon, Height(ellipsoid)
% track_color : トラックカラー(文字列: 'Y','M','C','R','G','B','W','K') default:Y
% point_color : ポイントカラー(文字列: 'Y','M','C','R','G','B','W','K') default:R
%
% [Argout]
%
% [Description]
% 時刻，緯度，経度，高度情報を受け取り，KMLファイルとして出力します
% （注）ジオイド高未対応のため高度には楕円体高がそのまま出力されます．

%-------------------------------------------------------------------------------%
% G-RitZ Ver. 0.1                                                               %
%                                                                               %
% output_kml.m                                                                  %
%                                                                               %
%-------------------------------------------------------------------------------%


% (B G R)
%--------------------------------------------
RGB_color={'00FFFF',...	% Yellow
           'FF00FF',...	% Magenta
           'FFFF00',...	% Cyan
           '0000FF',...	% Red
           '00FF00',...	% Green
           'FF0000',...	% Blue
           'FFFFFF',...	% White
           '000000'};	% Black

RGB={'Y','M','C','R','G','B','W','K'};

% カラー設定
%--------------------------------------------
if nargin < 4
	track_color=RGB_color{1};
	point_color=RGB_color{4};
else
	i = strcmp(track_color,RGB);
	j = strcmp(point_color,RGB);
	if any(i) && any(j)
		track_color=RGB_color{i};
		point_color=RGB_color{j};
	else
		track_color=RGB_color{1};
		point_color=RGB_color{4};
	end
end

% NaNを除外
%--------------------------------------------
iii = isnan(data(:,7));
data(iii,:) = [];

% TIME
%--------------------------------------------
time=data(:,1:6);

% POSITION
%--------------------------------------------
pos=data(:,7:9);
h=0;    % ジオイド高の扱いが必要．今バージョンではゼロとして扱う．

% ファイルオープン
%--------------------------------------------
fp=fopen(file,'w');

% XMLヘッダ(変更不可)
%--------------------------------------------
fprintf(fp,'<?xml version="1.0" encoding="UTF-8"?>\n');

% KML version2.0のネームスペース宣言(変更不可)
%--------------------------------------------
fprintf(fp,'<kml xmlns="http://earth.google.com/kml/2.0">\n');


% 本文開始
%--------------------------------------------
fprintf(fp,'<Document>\n');

% トラック
%--------------------------------------------
fprintf(fp,'<Placemark>\n');
fprintf(fp,'  <name>Rover d</name>\n');
fprintf(fp,'  <Style>\n');
fprintf(fp,'    <LineStyle>\n');
fprintf(fp,'      <color>aa%s</color>\n',track_color);
fprintf(fp,'    </LineStyle>\n');
fprintf(fp,'  </Style>\n');
fprintf(fp,'  <LineString>\n');
fprintf(fp,'    <coordinates>\n');
for n=1:size(pos,1)
%for n=1:10
	fprintf(fp,'       %015.10f,%015.10f,%015.10f\n',pos(n,2),pos(n,1),pos(n,3)-h);
end
fprintf(fp,'    </coordinates>\n');
fprintf(fp,'  </LineString>\n');
fprintf(fp,'</Placemark>\n');

% ポイント(フォルダに格納)
%--------------------------------------------
fprintf(fp,'<Folder>\n');
for n=1:size(pos,1)
%for n=1:10
%	fprintf(fp,'  <name>Rover Position</name>\n');
	fprintf(fp,'<Placemark>\n');
	fprintf(fp,'  <name>%4d-%02d-%02dT%02d:%02d:%04.2fZ</name>\n',time(n,1:6));
	fprintf(fp,'  <description>%4d-%02d-%02dT%02d:%02d:%04.2fZ</description>\n',time(n,1:6));
	fprintf(fp,'  <Snippet maxLines="2" ></Snippet>\n');
    fprintf(fp,'  <TimeStamp><when>%4d-%02d-%02dT%02d:%02d:%04.2fZ</when></TimeStamp>\n',time(n,1:6));
	fprintf(fp,'  <Style>\n');
	fprintf(fp,'    <BalloonStyle><text><![CDATA[$[description]]]></text></BalloonStyle>\n');
	fprintf(fp,'    <LabelStyle><scale>0</scale></LabelStyle>\n');
% 	fprintf(fp,'    <LabelStyle>\n');
% 	fprintf(fp,'      <scale>0</scale>\n');
% 	fprintf(fp,'    </LabelStyle>\n');
	fprintf(fp,'    <IconStyle>\n');
	fprintf(fp,'      <scale>0.3</scale>\n');
	fprintf(fp,'      <color>ff%s</color>\n',point_color);
	fprintf(fp,'      <Icon><href>http://maps.google.com/mapfiles/kml/pal2/icon26.png</href></Icon>\n');
	fprintf(fp,'    </IconStyle>\n');
	fprintf(fp,'  </Style>\n');
	fprintf(fp,'  <Point>\n');
%	fprintf(fp,'    <extrude>1</extrude>\n');
%	fprintf(fp,'    <altitudeMode>absolute</altitudeMode>\n');
	fprintf(fp,'    <coordinates>%15.9f,%15.9f,%15.9f</coordinates>\n',pos(n,2),pos(n,1),pos(n,3)-h);
	fprintf(fp,'  </Point>\n');
	fprintf(fp,'</Placemark>\n');
end
fprintf(fp,'</Folder>\n');

% 本文終了
%--------------------------------------------
fprintf(fp,'</Document>\n');

% ファイル終端
%--------------------------------------------
fprintf(fp,'</kml>\n');

fclose('all');

