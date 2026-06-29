clear
set_global;
est_prm.orgxyz = [-3748111.7048; 3635877.3894; 3650437.2133];   % 日々の座標値をセット
est_prm.file.rovobs = './Data/GRJE302/03221120.18o';            % 観測データファイル
est_prm.file.rovnav = {'./Data/GRJE302/03221120.18n'};          % 航法データファイル

orgxyz = est_prm.orgxyz;                                        % ENU原点をセット
[Eph, Ion, put, freq] = read_eph(est_prm);                      % エフェメリスを読み取り
[fido, Head] = rinexo_hread3(est_prm.file.rovobs);              % ヘッダ部分を読み取り

x = [0; 0; 0];                                                  % 初期値セット
b = 0;

for epoch = 1 : 10                                              % 10エポック分ループ
    Rnx = rinexo_dread3(fido, Head);                            % データを1エポック分読み取り
    tut = Rnx.time.sow;                                         % エポック時刻(SOW)を格納
    prn_v = Rnx.prn(Rnx.index.G);                               % 記録されている全GPS衛星prnを抽出
    rho_v = Rnx.data.G.C1C;                                     % 使用するデータのみを抽出

    [prn_a, rho_a, sat_xyz_a, sat_vel_a, dtsv_a] = sat_posG(Rnx.time, prn_v, Eph, rho_v, 1);
    
    [x, b, res] = ppls_simple(sat_xyz_a, rho_a, dtsv_a, x, b, [], [], []);

    err_ENU = xyz2enu(x, orgxyz);                               % ENU誤差
    fprintf('%4d %2d %2d %2d %2d %6.3f    E: %8.4f,    N: %8.4f,    U: %8.4f    sat. num: %3d\n', ...
        Rnx.time.ymdhms(1), Rnx.time.ymdhms(2:5), Rnx.time.ymdhms(6), ...
        err_ENU(1), err_ENU(2), err_ENU(3), length(prn_a));
end % end of [for: epoch]

fclose(fido);
