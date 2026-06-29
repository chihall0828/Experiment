function skyplot(p,varargin)


%%%% 入力オプションの解析
nVarargs = length(varargin);
prn = false;                                                % 既定値を設定
arrow = false;
stime = [];
etime = [];
if nVarargs > 0
    for i = 1 : nVarargs                                    % prn: on-->true, off-->false, 既定値: false
        if strcmp(varargin{i},'prn') && (i<nVarargs)
            if strcmp(varargin{i+1},'on')
                prn = true;
                i = i + 1;
            elseif strcmp(varargin{i+1},'off')
                prn = false;
                i = i + 1;
            end
        end
%
        if strcmp(varargin{i},'arrow') && (i<nVarargs)      % arrow: on-->true, off-->false, 既定値: false
            if strcmp(varargin{i+1},'on')
                arrow = true;
                i = i + 1;
            elseif strcmp(varargin{i+1},'off')
                arrow = false;
                i = i + 1;
            end
        end
%
        if strcmp(varargin{i},'stime') && (i<nVarargs)      % stime: 指定ありの場合stimeに時刻構造体をセット
            stime = set_time_struct(varargin{i+1});
            i = i + 1;
        end
%
        if strcmp(varargin{i},'etime') && (i<nVarargs)      % etime: 指定ありの場合etimeに時刻構造体をセット
            etime = set_time_struct(varargin{i+1});
            i = i + 1;
        end
    
    end
end

ne = size(p.time,1);  %総エポック数取得 
s_data = set_time_struct(p.time(1,2:3));                    % データの第1エポック時刻
e_data = set_time_struct(p.time(end,2:3));                  % データの最終エポック時刻
firstrow = 1;                                               % 描画開始エポック番号（デフォルト値）
lastrow = ne;                                               % 描画終了エポック番号（デフォルト値）
if ~isempty(stime)
    if (tdiff(stime,s_data)>=0) && (tdiff(e_data,stime)>=0) % 指定された描画開始時刻がデータの範囲に入っているか
       for i = 1 : ne                                       % 何行目に描画開始エポックがあるか探す
           c_data = set_time_struct(p.time(i,2:3));
           if tdiff(c_data,stime)>=0
               firstrow = i;                                % 描画開始エポックの行番号を格納
               break;
           end
       end
    end
end

if ~isempty(etime)
    if (tdiff(etime,s_data)>=0) && (tdiff(e_data,etime)>=0) % 指定された描画開始時刻がデータの範囲に入っているか
       for i = 1 : ne                                       % 何行目に描画終了エポックがあるか探す
           c_data = set_time_struct(p.time(i,2:3));
           if tdiff(c_data,etime)>=0
               lastrow = i;                                 % 描画終了エポックの行番号を格納
               break;
           end
       end
    end
end

if firstrow > lastrow                                       % 描画開始時刻が終了時刻よりも後になっている場合は既定値に戻す
    firstrow = 1;
    lastrow = ne;
end

p.ele = p.ele(firstrow:lastrow, :);                         % 描画対象のデータを抽出
p.azi = p.azi(firstrow:lastrow, :);
p.time = p.time(firstrow:lastrow, :);

% generate figure
%--------------------------------------------
newfig([900,600]);                                          % New figure

TT=[datestr(p.time(1,5:10),'yyyy/mm/dd HH:MM:SS'),' - ',...
	datestr(p.time(end,5:10),'mm/dd HH:MM:SS'),' GPST'];

nn=1;np=1;
margin=[0.05,0.05,0.07,0.013];                              % [left,right,figure top/bottom,axes top/bottom]
h=(1-2*margin(3))/np;
pos=[margin(1),...
	(np-nn)*h+margin(3)+2*margin(4),...
	1-margin(1)-margin(2),...
	h-4*margin(4)];                                         % [left,bottom,width,height]
yt=[];                                                      % ytick
yl={};                                                      % yticklabel
ylm=[-95,95];                                               % ylim
xt=[];                                                      % xtick
xl={};                                                      % xticklabel
xlm=[-95,95];                                               % xlim
ax=newaxes(pos,xt,xl,xlm,yt,yl,ylm);                        % New axes
axis equal
axis off
patch(90*sin(0:pi/36:2*pi),90*cos(0:pi/36:2*pi),'w','linestyle','none');   % 円の作成(背景は白)

% 方位角の目盛り
%--------------------------------------------
label='NESW';
for k=0:30:330
	plot([0 90*sin(k*pi/180)],[0 90*cos(k*pi/180)],'Color','k','LineStyle',':');
	if mod(k,90)==0                                                        % 30度ごとに線プロット
		str=label(k/90+1);
		text(95*sin(k*pi/180),95*cos(k*pi/180),str,...
				'horizontal','center','FontSize',16,'FontWeight','bold');  % 90度ごとに目盛り(文字)
	else
		str=num2str(k);
		text(95*sin(k*pi/180),95*cos(k*pi/180),str,...
				'horizontal','center','FontSize',12,'FontWeight','demi');  % 30度ごとに目盛り(数字)
	end
end

% 仰角の目盛り
%--------------------------------------------
for k=1:6
	if k~=6
		line(15*k*cos(0:0.001:2*pi),15*k*sin(0:0.001:2*pi),...
				'LineStyle',':','LineWidth',0.1,'Color','k');              % 15度ごとに点線プロット
	else
		line(15*k*cos(0:0.001:2*pi),15*k*sin(0:0.001:2*pi),...
				'LineStyle','-','LineWidth',0.1,'Color','k');              % 最後は線プロット
	end
end
for k=0:30:90
	text(0,k,num2str(90-k),'HorizontalAlignment','center',...
			'FontSize',12,'FontWeight','demi','Color','k');                % 30度ごとに目盛り
end

azi0=p.azi/180*pi;
ele0=p.ele/180*pi;
azi0(find(ele0<0)) = NaN;                                                  % 仰角が負の部分をNaNとする
ele0(find(ele0<0)) = NaN;                                                  % 仰角が負の部分をNaNとする
sat = find(sum(~isnan(ele0),1));                                           % 全ての仰角がNaNでない衛星（プロットすべき衛星）を抽出
ns = length(sat);
if ns > 0                                                                  % プロットすべきものがあれば
	ele = ele0*180/pi;                                                     % 仰角を度に変換
	xpol = (90-ele).*sin(azi0);                                            % Xの値(sinに仰角, 方位角を利用)
	ypol = (90-ele).*cos(azi0);                                            % Yの値(cosに仰角, 方位角を利用)
    if size(xpol,1) > 1                                                    % 2エポック以上のデータがあるときだけラインを引く
        pol = plot(xpol(:,sat),ypol(:,sat),...
                    'Color',[1,0.0,0],'LineWidth',2);                      % skyplot(可視衛星，赤色)
    end
    if prn                                                                 % PRN番号と矢印の表示
        hold on;
        for k = 1 : ns                                      
            first = find(ele(:,sat(k))>0,1,'first');                       % 仰角が正となる始めの行番号 
            x1st = (90-ele(first,sat(k))).*sin(azi0(first,sat(k)));        % Xの値・プロット開始する座標 
            y1st = (90-ele(first,sat(k))).*cos(azi0(first,sat(k)));        % Yの値・プロット開始する座標
            pol = plot(x1st,y1st,...                                       % プロット開始座標に丸印を打つ（GNSS対応する場合はシンボルを変えれば良い）
                'Color',[1,0.0,0],'LineWidth',2, 'Marker', 'o', ...
                'MarkerSize',16,'MarkerFaceColor','w');
            str = num2str(sat(k));
            text(x1st,y1st,str,'horizontal','center','FontSize',8);        % 丸印の中にPRN番号を打つ
        end
    end
    if arrow
        hold on;
        for k = 1 : ns                                      
            first = find(ele(:,sat(k))>0,1,'first');                       % 仰角が正となる始めの行番号 
            last  = find(ele(:,sat(k))>0,1,'last');                        % 仰角が正である最後の行番号
            if first ~= last
                xlast = (90-ele(last,sat(k))).*sin(azi0(last,sat(k)));              % Xの値・最終プロットの座標 
                ylast = (90-ele(last,sat(k))).*cos(azi0(last,sat(k)));              % Yの値・最終プロットの座標
                xlast_1 = (90-ele((last-1),sat(k))).*sin(azi0((last-1),sat(k)));	% Xの値・最終プロットの一つ手前の座標 
                ylast_1 = (90-ele((last-1),sat(k))).*cos(azi0((last-1),sat(k)));	% Yの値・最終プロットの一つ手前の座標
                angle = atan2((ylast-ylast_1),(xlast-xlast_1))/pi*180;              % プロット最終部分の衛星の移動方向（角度）を求める
                text(xlast,ylast,'>','horizontal','center','Color',[1,0.0,0],...
                    'FontSize',14,'FontWeight','bold','Rotation',angle);            % 衛星の移動方向へ文字'>'を回転させて矢印もどきにする
            end
        end
    end    
end
title({TT; ''});                                                           % タイトル描画，title

% new figure
%-------------------------------------------------------------------------------
function newfig(siz)
screen=get(0,'screensize');                                                % スクリーンサイズ取得
pos=[(screen(3)-siz(1))/2 (screen(4)-siz(2))/2 siz(1) siz(2)];             % position
figure('Position',pos);                                                	   % figureを指定位置・サイズで作成

% new axes
%-------------------------------------------------------------------------------
function ax=newaxes(pos,xt,xl,xlm,yt,yl,ylm)
ax=axes('position',pos);                                                   % New axes
hold on, grid on, box on                                                   % hold, grid, box
set(ax,'fontname','Times New Roman','fontsize',14);                        % fontname, fontsize
set(ax,'xlim',[xlm(1),xlm(end)]);                                          % xlim
set(ax,'xtick',xt,'xticklabel',xl);                                        % xtick, xticklabel
set(ax,'ylim',[ylm(1),ylm(end)]);                                          % ylim
set(ax,'ytick',yt,'yticklabel',yl);                                        % ytick, yticklabel
