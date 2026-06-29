clear
set_global;
est_prm.orgxyz = [];                                            % ENU座標の原点 empty

est_prm.file.rovobs = './Data/Kinematic/COM6_210612_050644_rover1.obs';          % 観測データファイル
est_prm.file.rovnav = {'./Data/Kinematic/COM6_210612_050644_rover1.nav'};        % 航法データファイル
est_prm.stime  = '2021/06/12/05/58/53';                         % 開始時刻
est_prm.etime  = '2021/06/12/05/59/32';                         % 終了時刻
est_prm.reject.G = [];                                          % 除外対象の衛星

orgxyz = est_prm.orgxyz;                                        % ENU原点をセット
rejG = est_prm.reject.G;                                        % 除外するGPS衛星をセット
[Eph, Ion, put, freq] = read_eph(est_prm);                      % エフェメリスを読み取り
[fido, Head] = rinexo_hread3(est_prm.file.rovobs);              % ヘッダ部分を読み取り

x = [0; 0; 0];                                                  % 初期値セット
x_SD = [0; 0; 0];                                                  % 初期値セット
x_SDB = [0; 0; 0];


b = 0;

if isempty(est_prm.stime)                                       % 開始時刻を設定
    time_s = Head.firstObsTime;
else
    time_s = set_time_struct(est_prm.stime);
end

if isempty(est_prm.etime)                                       % 終了時刻を設定
    time_e = Head.lastObsTime;
else
    time_e = set_time_struct(est_prm.etime);
end

% 結果格納用構造体準備
%--------------------------------------------
te = Head.totalEpoch;
Result.lspp.time   = NaN(te, 9);
Result.lspp.pos    = NaN(te, 9);
Result.lspp.dtr    = NaN(te, 1);
Result.lspp.res    = NaN(te, 32);
Result.lspp.prn.v  = NaN(te, 32);
Result.lspp.prn.a  = NaN(te, 32);
Result.lspp.prn.u  = NaN(te, 32);
Result.lspp.satnum = NaN(te, 3);

epoch = 0;
while 1                                                         % 無限ループ
    Rnx = rinexo_dread3(fido, Head);                            % データを1エポック分読み取り
    
    % end 判定
    %--------------------------------------------
    if isempty(Rnx)                                             % エポックデータが読込まれなかった場合演算終了
        break;
    elseif tdiff(time_e, Rnx.time) < 0                          % エポック時刻(Rnx.time)が終了指定時刻(time_s)に到達したら演算終了
        break;
    end
    
    %--- start 判定
    %--------------------------------------------
    if tdiff(time_s, Rnx.time) > 0                              % エポック時刻(Rnx.time)が開始指定時刻(time_s)に到達したら演算開始
        continue;
    end

    epoch = epoch + 1;
    
    tut = Rnx.time.sow;                                         % エポック時刻(SOW)を格納
    prn_v = Rnx.prn(Rnx.index.G);                               % 記録されている全GPS衛星prnを抽出
    rho_v = Rnx.data.G.C1C;                                     % C1Cの全データを抽出
    

    [prn_a, rho_a, sat_xyz_a, sat_vel_a, dtsv_a] = sat_posG(Rnx.time, prn_v, Eph, rho_v, 1);%prnで指定された衛星の座標，衛星時計誤差を求めて返します
    

    
    irejG = ismember(prn_a, rejG);                              % 除外衛星に対してtrue
    iuG = ~irejG;                                               % 使用衛星に対してtrue
    prn_u = prn_a(iuG);                                         % 使用衛星のデータを抽出
    rho_u = rho_a(iuG);
    sat_xyz_u = sat_xyz_a(:,iuG);
    dtsv_u = dtsv_a(iuG);

    
    %------------一重差をとらない場合の座標--------------------------------------
    [x, b, res, x_SD] = ppls_simple_bhikaku(sat_xyz_u, rho_u, dtsv_u, x_SD, x, b, [], [], [], prn_u, rho_u);
    % 基準衛星の選出
%     for i=1:length(prn_u)
%     [ele(i,1),azi(i,1),ee1(i,:)]=azel(x,sat_xyz_u(:,i));
%     end
    
%   % -----------SD------------------------------------------------------------
%   C=combnk(1:length(prn_u),2);                                  % 衛星の組み合わせ
%   for i=1:length(C)
%   SD(i,1) = rho_u(C(i,1)) - rho_u(C(i,2));                      % rho : コード擬似距離 
%   dtsv_SD(i,1) = dtsv_u(C(i,1)) -dtsv_u(C(i,2));                % dtsv : 衛星時計誤差
%   end
% 
%     [x_SD, res_SD] = ppls_simple_SD(sat_xyz_u, SD, dtsv_SD, x, [], [], [], prn_u);
%     
%     if isempty(orgxyz) && ~isnan(b)                              % ENU座標原点が未指定なら測位結果を使う
    if isempty(orgxyz)
    orgxyz = x;
    orgxyz_SD =x_SD;
    end
        
    
    
    enu = xyz2enu(x, orgxyz);                                   % ENU座標
    enu_SD = xyz2enu(x_SD, orgxyz_SD);                                   % ENU座標

    llh = xyz2llh(x).*[RAD2DEG; RAD2DEG; 1];                    % 測地座標
    llh_SD = xyz2llh(x_SD).*[RAD2DEG; RAD2DEG; 1];                    % 測地座標

      % 測位結果格納
    %--------------------------------------------
    Result.lspp.time(epoch, :) = [epoch Rnx.time.week Rnx.time.sow Rnx.time.ymdhms];
    Result.lspp.pos(epoch, :)  = [x' llh' enu'];
%     Result.lspp.dtr(epoch, 1)  = b/CC;
%     Result.lspp.res(epoch, prn_u-1) = res'; 
    Result.lspp.prn.v(epoch, prn_v)  =prn_v';
    Result.lspp.prn.a(epoch, prn_a)  =prn_a';
    Result.lspp.prn.u(epoch, prn_u)  =prn_u';
    Result.lspp.satnum(epoch, :) = [length(prn_v) length(prn_a) length(prn_u)];

    % 測位結果格納_一重差
    %--------------------------------------------
    Result.lspp.time_SD(epoch, :) = [epoch Rnx.time.week Rnx.time.sow Rnx.time.ymdhms];
    Result.lspp.pos_SD(epoch, :)  = [x_SD' llh_SD' enu_SD'];
%     Result.lspp.dtr(epoch, 1)  = b/CC;
%     Result.lspp.res(epoch, prn_u-1) = res'; 
    Result.lspp.prn.v_SD(epoch, prn_v)  =prn_v';
    Result.lspp.prn.a_SD(epoch, prn_a)  =prn_a';
    Result.lspp.prn.u_SD(epoch, prn_u)  =prn_u';
    Result.lspp.satnum_SD(epoch, :) = [length(prn_v) length(prn_a) length(prn_u)];


    % 測位結果表示
    %--------------------------------------------
%     s1=sprintf("%7d | ",epoch);
%     s2=sprintf("%4d %02d %02d %02d:%02d:%06.3f | ",Rnx.time.ymdhms);
%     s3=sprintf("%11.4f %11.4f %11.4f | ", enu);
%     s4=sprintf("%2d | ",length(prn_u));
%     s5=sprintf("PRN: ");
%     s6=sprintf("%2d  ",sort(prn_u));
%     s=strcat(s1,s2,s3,s4,s5,s6);
%     message = '';
%     fprintf("%s\n", s);    
    s1=sprintf("%7d | ",epoch);
    s2=sprintf("%4d %02d %02d %02d:%02d:%06.3f | ",Rnx.time.ymdhms);
    s3=sprintf("%11.4f %11.4f %11.4f | ", enu_SD);
    s4=sprintf("%2d | ",length(prn_u));
    s5=sprintf("PRN: ");
    s6=sprintf("%2d  ",sort(prn_u));
    s=strcat(s1,s2,s3,s4,s5,s6);
    message = '';
    fprintf("%s\n", s);    
    
    
    
    SD = [];
    dtsv_SD = [];
end % end of [while 1]
fclose(fido);

% Resultの余分を削除
%--------------------------------------------
if epoch < te
    drow = epoch+1 : te;
    Result.lspp.time(drow, :) = [];
    Result.lspp.pos(drow, :)  = [];
    Result.lspp.dtr(drow)  = [];
    Result.lspp.res(drow, :) = [];
    Result.lspp.prn.v(drow, :)  = [];
    Result.lspp.prn.a(drow, :)  = [];
    Result.lspp.prn.u(drow, :)  = [];
    Result.lspp.satnum(drow, :) = [];
end

% 測位結果のプロット
%--------------------------------------------
% EN平面座標
figure
scatter(Result.lspp.pos(:,7),Result.lspp.pos(:,8))
hold on
scatter(Result.lspp.pos_SD(:,7),Result.lspp.pos_SD(:,8))
xlabel('E [m]');
ylabel('N [m]');
axis equal
grid on


figure
% E座標時系列
subplot(3,1,1)
plot(Result.lspp.time(:,1),Result.lspp.pos(:,7))
hold on
plot(Result.lspp.time_SD(:,1),Result.lspp.pos_SD(:,7),'-r')


xlabel('Epoch');
ylabel('E [m]');
grid on

% N座標時系列
subplot(3,1,2)
plot(Result.lspp.time(:,1),Result.lspp.pos(:,8))
hold on
plot(Result.lspp.time_SD(:,1),Result.lspp.pos_SD(:,8),'-r')

xlabel('Epoch');
ylabel('N [m]');
grid on

% U座標時系列
subplot(3,1,3)
plot(Result.lspp.time(:,1),Result.lspp.pos(:,9))
hold on
plot(Result.lspp.time(:,1),Result.lspp.pos_SD(:,9),'-r')

xlabel('Epoch');
ylabel('U [m]');
grid on

output_kml('kinematic.kml',[Result.lspp.time(:,4:9),Result.lspp.pos(:,4:6)],'B','G');
