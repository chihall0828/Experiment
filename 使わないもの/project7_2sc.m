clear

Mu         = 3.986005e14;                                       % 地心重力定数 [m^3s^{-2}](WGS-84)
OMGE       = 7.2921151467e-5;                                   % 地球自転角速度 [rad/s](WGS-84)
CC         = 299792458;                                         % 光速 [m/s](WGS-84)
PI         = 3.1415926535898;                                   % 円周率(IS-GPS-200)(WGS-84)
FF         = -4.442807633e-10;                                  % 相対論に関する誤差補正係数(IS-GPS-200)


orgxyz = [-3748111.7048; 3635877.3894; 3650437.2133];           % 日々の座標値をセット


est_prm.file.rovobs = './Data/GRJE302/03221120.18o';            % 観測データファイル
est_prm.file.rovnav = {'./Data/GRJE302/03221120.18n'};          % 航法データファイル

[Eph, Ion, put, freq] = read_eph(est_prm);                      % エフェメリスを読み取り

[fido, Head] = rinexo_hread3(est_prm.file.rovobs);              % ヘッダ部分を読み取り

prn = [10 12 14 24 25];                                         % prn番号を指定

x = [0; 0; 0];                                                  % 初期値セット
b = 0;

for epoch = 1 : 10                                              % 10エポック分ループ
    Rnx = rinexo_dread3(fido, Head);                            % データを1エポック分読み取り
    tut = Rnx.time.sow;                                         % エポック時刻(SOW)を格納
    ind = eph_search(Rnx.time, prn, Eph);                       % エフェメリスの選択
    eph = Eph(:,ind);                                           % 使用するエフェメリスを格納
    Rnx.prn(Rnx.index.G);                                       % 記録されている全GPS衛星prnを確認
    rho = Rnx.data.G.C1C([4 7 3 6 8]);                          % 使用するデータのみを抽出

    for i = 1 : 5                                               % 衛星毎,5衛星分くり返し  
        eph_year     = eph(2,i);
        eph_month    = eph(3,i);
        eph_day      = eph(4,i);
        eph_hour     = eph(5,i);
        eph_min      = eph(6,i);
        eph_sec      = eph(7,i);
        eph_a0       = eph(8,i);
        eph_a1       = eph(9,i);
        eph_a2       = eph(10,i);
        eph_Crs      = eph(12,i);
        eph_Deln     = eph(13,i);
        eph_M0       = eph(14,i);
        eph_Cuc      = eph(15,i);
        eph_e        = eph(16,i);
        eph_Cus      = eph(17,i);
        eph_sqrta    = eph(18,i);
        eph_toe      = eph(19,i);
        eph_Cic      = eph(20,i);
        eph_Omega0   = eph(21,i);
        eph_Cis      = eph(22,i);
        eph_I0       = eph(23,i);
        eph_Crc      = eph(24,i);
        eph_omega    = eph(25,i);
        eph_Omegadot = eph(26,i);
        eph_Idot     = eph(27,i);
        eph_tgd      = eph(33,i);

        Toc = set_time_struct([eph_year, eph_month, eph_day, eph_hour,...
                               eph_min, eph_sec]);                  % 時刻構造体にtocをセット
        eph_toc = Toc.sow;

        a = eph_sqrta * eph_sqrta;                                  % 2. 軌道長半径
        n = sqrt(Mu/a^3) + eph_Deln;                                % 3. 平均運動

        dtp = 0;                                                    % 4. 衛星時計誤差を求める
        for k = 1 : 10
            dtp_old = dtp;                                          % 4-(a)
            tp = tut - (rho(i) / CC) - dtp_old;                     % 4-(b) 

            t_toe = tp - eph_toe;                                   % tp-(t_oe)を計算
            if ( t_toe > 302400)
                t_toe = t_toe - 604800;
            elseif (t_toe < -302400)
                t_toe = t_toe + 604800;
            end

            M = eph_M0 + n*t_toe;                                   % 4-(c) 平均近点角

            E = M;
            for j = 1 : 10                                          % 4-(d) 離心近点角
                E_old = E;                                          % 4-(d)-i
                E = E - (M - E + eph_e*sin(E)) ...                  % 4-(d)-ii
                    / (eph_e*cos(E) - 1);
                if abs(E - E_old) < 1e-14                           % 4-(d)-iii
                    break;
                end
            end
            dtr = FF*eph_e*eph_sqrta*sin(E);                        % 4-(e) 相対論補正値
            t_toc = tp - eph_toc;                                   % t-(t_oc)を計算
            if ( t_toc > 302400)
                t_toc = t_toc - 604800;
            elseif (t_toc < -302400)
                t_toc = t_toc + 604800;
            end
            dtp = eph_a0 + eph_a1*(t_toc) ...                       % 4-(f) 衛星時計誤差
                  + eph_a2*(t_toc)*(t_toc) + dtr - eph_tgd;
            if abs(dtp - dtp_old) < 1e-14                           % 4-(g)
                break;
            end
        end
        dtsv(i,1) = dtp;                                            % 衛星時計誤差を格納

        %5. 真近点角
        nu = atan2(sqrt(1-eph_e*eph_e)*sin(E), cos(E)-eph_e);

        %6. 緯度引数，軌道半径，軌道傾斜角 
        Phit = eph_omega + nu;
        dPhi = eph_Cus*sin(2*Phit) + eph_Cuc*cos(2*Phit);
        dr   = eph_Crs*sin(2*Phit) + eph_Crc*cos(2*Phit);
        dI   = eph_Cis*sin(2*Phit) + eph_Cic*cos(2*Phit);

        %7. 緯度引数，軌道半径，軌道傾斜角
        Phi = Phit + eph_Cus*sin(2*Phit) + eph_Cuc*cos(2*Phit);
        r = a*(1-eph_e*cos(E)) + dr;
        I = eph_I0 + eph_Idot*t_toe + dI;

        %8. 昇交点経度
        Omegal = eph_Omega0 + (eph_Omegadot - OMGE)*t_toe ...
                 - OMGE*eph_toe;
        Omegal = rem(Omegal+2*PI,2*PI);                             % 2piの整数倍を除去

        %9. 軌面内での直交座標
        xI = r*cos(Phi);
        yI = r*sin(Phi);

        %10. WGS-84系での座標
        sat_xyz(1,1) = xI*cos(Omegal) - yI*cos(I)*sin(Omegal);
        sat_xyz(2,1) = xI*sin(Omegal) + yI*cos(I)*cos(Omegal);
        sat_xyz(3,1) = yI*sin(I);

        s(:,i) = sat_xyz;                                           % 衛星座標を格納
    end

    for i = 1: 10
        tx = x;                                                     % 12.
        H = zeros(5,3);
        tr = zeros(5,1);
        for j = 1 : 5                                               % 衛星毎,5衛星分くり返し 
            tau = rho(j)/CC - b/CC + dtsv(j,1);                     % 13. 伝搬時間
            omegatup = OMGE * tau;                                  % 14. 衛星座標回転
            Rz = [ cos(omegatup) sin(omegatup) 0; ...               
                  -sin(omegatup) cos(omegatup) 0; ...
                              0            0 1];                               
            satxyz = Rz * [s(:,j)];                                 
            tr(j,1) = norm( tx - satxyz );
            H(j,:) = ( tx - satxyz )'./ tr(j,1);
        end
        y = rho - tr + CC*dtsv + H*tx;                              % 線形化後の観測ベクトル作成
        H = [H ones(5,1)];
        tmp = inv(H'*H)*H'*y;                                       % 最小2乗推定値
        x = tmp(1:3);                                               % 座標推定値を格納
        b = tmp(4);                                                 % 受信機時計誤差推定値を格納
        if norm(x-tx) < 5e-3
            break;
        end
    end
    err_ENU = xyz2enu(x, orgxyz);                                    % ENU誤差
    fprintf('%4d %2d %2d %2d %2d %6.3f    ', Rnx.time.ymdhms(1), Rnx.time.ymdhms(2:5), Rnx.time.ymdhms(6));
    fprintf('E: %.4f,    N: %.4f,    U: %.4f\n', err_ENU(1), err_ENU(2), err_ENU(3));
end

fclose(fido);
