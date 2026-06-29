clear
set_global;
est_prm.orgxyz = [-3748111.7048; 3635877.3894; 3650437.2133];   % 日々の座標値
est_prm.file.rovobs = './Data/GRJE302/03221120.18o';            % 観測データファイル
est_prm.file.rovnav = {'./Data/GRJE302/03221120.18n'};          % 航法データファイル
est_prm.stime  = '2018/04/22/00/00/00';                         % 開始時刻
est_prm.etime  = '2018/04/22/00/04/30';                         % 終了時刻
est_prm.reject.G = [29 31 32];                                  % 除外対象の衛星

orgxyz = est_prm.orgxyz;                                        % ENU原点をセット
rejG = est_prm.reject.G;                                        % 除外するGPS衛星をセット
[Eph, Ion, put, freq] = read_eph(est_prm);                      % エフェメリスを読み取り
[fido, Head] = rinexo_hread3(est_prm.file.rovobs);              % ヘッダ部分を読み取り

x = [0; 0; 0];                                                  % 初期値セット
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

    tut = Rnx.time.sow;                                         % エポック時刻(SOW)を格納
    prn_v = Rnx.prn(Rnx.index.G);                               % 記録されている全GPS衛星prnを抽出
    rho_v = Rnx.data.G.C1C;                                     % C1Cの全データを抽出

    [prn_a, rho_a, sat_xyz_a, sat_vel_a, dtsv_a] = sat_posG(Rnx.time, prn_v, Eph, rho_v, 1);
    
    irejG = ismember(prn_a, rejG);                              % 除外衛星に対してtrue
    iuG = ~irejG;                                               % 使用衛星に対してtrue
    prn_u = prn_a(iuG);                                         % 使用衛星のデータを抽出
    rho_u = rho_a(iuG);
    sat_xyz_u = sat_xyz_a(:,iuG);
    dtsv_u = dtsv_a(iuG);
    
    [x, b, res] = ppls_simple(sat_xyz_u, rho_u, dtsv_u, x, b, [], [], []);

    err_ENU = xyz2enu(x, orgxyz);                               % ENU誤差
    fprintf('%4d %2d %2d %2d %2d %6.3f    E: %8.4f,    N: %8.4f,    U: %8.4f    sat. num: %3d\n', ...
        Rnx.time.ymdhms(1), Rnx.time.ymdhms(2:5), Rnx.time.ymdhms(6), ...
        err_ENU(1), err_ENU(2), err_ENU(3), length(prn_u));
end % end of [while 1]

fclose(fido);
