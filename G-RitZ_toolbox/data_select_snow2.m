function [Data, prn] = data_select_snow2(Rov, Ref, prn, ele_rov, ele_ref, azi_rov, azi_ref, sat_rov, sat_ref, est_prm)
    
    global RAD2DEG lam1G lam1J lam2G lam2J lam1E lam5G lam5J lam5Ea lam1S lam5S
    MAX_SAT = 650;

    %--- 強制的に使用しない衛星の指定
    %--------------------------------------------
%     indRej = zeros(650,1);
%     indRej(est_prm.rej.all) = 1;
%     
%     ele_rov_all = NaN(650,1);                                        % 仰角をprnを行番号にして格納．存在しない衛星にはNaN埋め
%     ele_ref_all = NaN(650,1);
%     ele_rov_all(prn.rova,1) = ele_rov;
%     ele_ref_all(prn.refa,1) = ele_ref;
% 
%     azi_rov_all = NaN(650,1);                                        % 方位角をprnを行番号にして格納．存在しない衛星にはNaN埋め
%     azi_ref_all = NaN(650,1);
%     azi_rov_all(prn.rova,1) = azi_rov;
%     azi_ref_all(prn.refa,1) = azi_ref;
%     
%     sat_rov_all = NaN(650,3);
%     sat_ref_all = NaN(650,3);
%     sat_rov_all(prn.rova,1:3) = sat_rov;
%     sat_ref_all(prn.refa,1:3) = sat_ref;
%     
%    
%     
%     ind_ele_OK = (ele_rov_all * RAD2DEG > est_prm.ele_mask) & (ele_ref_all * RAD2DEG > est_prm.ele_mask); % 仰角計算済み＝衛星座標有り

    if est_prm.gps == 1
        iGrov = Rov.index.G;
        pGrov = Rov.prn(iGrov);         % RovのGPSのprn
%         iGref = Ref.index.G;
%         pGref = Ref.prn(iGref);         % RefのGPSのprn
    end                                                 

%     if est_prm.gal == 1
%         iErov = Rov.index.E;
%         pErov = Rov.prn(iErov);          % RovのQZSのprn
%         iEref = Ref.index.E;
%         pEref = Ref.prn(iEref);          % RefのQZSのprn
%     end
% 
    if est_prm.qzs == 1
        iJrov = Rov.index.J;
        pJrov = Rov.prn(iJrov);          % RovのQZSのprn
%         iJref = Ref.index.J;
%         pJref = Ref.prn(iJref);          % RefのQZSのprn
    end                                                 
%     if est_prm.bds == 1; indC = Rnx.index.C; end
%     if est_prm.irn == 1; indI = Rnx.index.I; end
% 
%    if est_prm.sbs ==1
%        iSrov = Rov.index.S;
%        pSrov = Rov.prn(iSrov);          % RovのQZSのprn
%        iSref = Ref.index.S;
%        pSref = Ref.prn(iSref);          % RefのQZSのprn
%    end



    C1rov = NaN(650,1);
    C2rov = NaN(650,1);
    C5rov = NaN(650,1);
    L1rov = NaN(650,1);
    L2rov = NaN(650,1);
    L5rov = NaN(650,1);
    S1rov = NaN(650,1);
    S2rov = NaN(650,1);
    S5rov = NaN(650,1);
    D1rov = NaN(650,1);
    D2rov = NaN(650,1);
    
    
    C1ref = NaN(650,1);
    C2ref = NaN(650,1);
    C5ref = NaN(650,1);
    L1ref = NaN(650,1);
    L2ref = NaN(650,1);
    L5ref = NaN(650,1);
    S1ref = NaN(650,1);
    S2ref = NaN(650,1);
    S5ref = NaN(650,1);
    D1ref = NaN(650,1);
    D2ref = NaN(650,1);
    
    lliL1rov = zeros(650,1);
    lliL1ref = zeros(650,1);
    lliL2rov = zeros(650,1);
    lliL2ref = zeros(650,1);

    
    %--- GPSを抽出
    if est_prm.c1g                                                         % GPS L1 code 
        c1nameG = est_prm.name.GL1code;
        C1rov(pGrov) = Rov.data.G.(c1nameG);
%         C1ref(pGref) = Ref.data.G.(c1nameG);
    end
    if est_prm.c2g                                                         % GPS L2 code
        c2nameG = est_prm.name.GL2code;
        C2rov(pGrov) = Rov.data.G.(c2nameG);
% %         C2ref(pGref) = Ref.data.G.(c2nameG);
    end
%     if est_prm.c5g                                                       % GPS L5 code
%         c5nameG = est_prm.name.GL5code;
%         C5rov(pGrov) = Rov.data.G.(c5nameG);
% %         C5ref(pGref) = Ref.data.G.(c5nameG);
%     end
    if est_prm.l1g                                                         % GPS L1 phase
        l1nameG = est_prm.name.GL1phase;
        L1rov(pGrov) = Rov.data.G.(l1nameG) * lam1G;
%         L1ref(pGref) = Ref.data.G.(l1nameG) * lam1G;
        lliL1rov(pGrov) = (Rov.lli.G.(l1nameG) == 1) | (Rov.lli.G.(l1nameG) == 5);
%         lliL1ref(pGref) = (Ref.lli.G.(l1nameG) == 1) | (Ref.lli.G.(l1nameG) == 5);
    end
    if est_prm.l2g                                                         % GPS L2 phase
        l2nameG = est_prm.name.GL2phase;
        L2rov(pGrov) = Rov.data.G.(l2nameG) * lam2G;
% %         L2ref(pGref) = Ref.data.G.(l2nameG) * lam2G;
        lliL2rov(pGrov) = (Rov.lli.G.(l2nameG) == 1) | (Rov.lli.G.(l2nameG) == 5);
% %         lliL2ref(pGref) = (Ref.lli.G.(l2nameG) == 1) | (Ref.lli.G.(l2nameG) == 5);
    end
    if est_prm.d1g                                                         % GPS L1 doppler
        d1nameG = est_prm.name.GL1doppler;
        D1rov(pGrov) = Rov.data.G.(d1nameG) * lam1G;
    end
    if est_prm.d2g                                                         % GPS L2 doppler
        d2nameG = est_prm.name.GL2doppler;
        D2rov(pGrov) = Rov.data.G.(d2nameG) * lam2G;
    end
%     
% %     disp([any(lliL1rov(1:32)) any(lliL1ref(1:32)) any(lliL2rov(1:32)) any(lliL2ref(1:32))])
%     
%     if est_prm.l5g                                                       % GPS L5 phase
%         l5nameG = est_prm.name.GL5phase;
%         L5rov(pGrov) = Rov.data.G.(l5nameG) * lam5G;
%         L5ref(pGref) = Ref.data.G.(l5nameG) * lam5G;
%     end
%     if est_prm.c1g || est_prm.l1g
% %         s1nameG = est_prm.name.GL1snr;
% %         S1rov(pGrov) = Rov.data.G.(s1nameG);
% %         S1ref(pGref) = Ref.data.G.(s1nameG);
%         S1rov(pGrov) = Rov.data.G.S1C;
% %         S1ref(pGref) = Ref.data.G.S1C;
%     end
%     if est_prm.c2g || est_prm.l2g
% %         s2nameG = est_prm.name.GL2snr;
%         S2rov(pGrov) = Rov.data.G.S2W;
%         S2ref(pGref) = Ref.data.G.S2W;
%     end
%     if est_prm.c5g || est_prm.l5g
% %         s5nameG = est_prm.name.GL5snr;
%         S5rov(pGrov) = Rov.data.G.S5X;
%         S5ref(pGref) = Ref.data.G.S5X;
%     end
%     

%     %--- Dopplerを抽出
%     if est_prm.c1g || est_prm.l1g
% %         d1nameG = est_prm.name.GL1doppler;
% %         d1rov(pGrov) = Rov.data.G.(d1nameG);
% %         d1ref(pGref) = Ref.data.G.(d1nameG);
%     end
%     if est_prm.c2g || est_prm.l2g
% %         d2nameG = est_prm.name.GL2doppler;
% %         d2rov(pGrov) = Rov.data.G.(d2nameG);
% %         d2ref(pGref) = Ref.data.G.(d2nameG);
%     end
%     if est_prm.c5g || est_prm.l5g
% %         d5nameG = est_prm.name.GL5doppler;
% %         d5rov(pGrov) = Rov.data.G.(d5nameG);
% %         d5ref(pGref) = Ref.data.G.(d5nameG);
%     end


    
%     %--- GALを抽出
%     if est_prm.c1e                                                       % GAL L1 code
%         C1rov(pErov) = Rov.data.E.(est_prm.c1ename);
%         C1ref(pEref) = Ref.data.E.(est_prm.c1ename);
%     end
%     if est_prm.l1e                                                       % GAL L1 phase
%         L1rov(pErov) = Rov.data.E.(est_prm.l1ename) * lam1E;
%         L1ref(pEref) = Ref.data.E.(est_prm.l1ename) * lam1E;       
%     end
%     if est_prm.c5ea                                                      % GAL L5 code
%         C5rov(pErov) = Rov.data.E.(est_prm.c5eaname);
%         C5ref(pEref) = Ref.data.E.(est_prm.c5eaname);
%     end
%     if est_prm.l5ea                                                      % GAL L5 phase
%         L5rov(pErov) = Rov.data.E.(est_prm.l5eaname) * lam5Ea;
%         L5ref(pEref) = Ref.data.E.(est_prm.l5eaname) * lam5Ea;
%     end 
%     
%     %--- QZSを抽出
    if est_prm.c1j
        C1rov(pJrov) = Rov.data.J.(est_prm.name.c1jname);
%         C1ref(pJref) = Ref.data.J.(est_prm.c1jname);
    end
    if est_prm.c2j
        C2rov(pJrov) = Rov.data.J.(est_prm.name.c2jname);
%         C2ref(pJref) = Ref.data.J.(est_prm.c2jname);
    end
%     if est_prm.c5j
%         C5rov(pJrov) = Rov.data.J.(est_prm.c5jname);
%         C5ref(pJref) = Ref.data.J.(est_prm.c5jname);
%     end
    if est_prm.l1j
        L1rov(pJrov) = Rov.data.J.(est_prm.name.l1jname) * lam1J;
%         L1ref(pJref) = Ref.data.J.(est_prm.l1jname) * lam1J;
    end
    if est_prm.l2j
        L2rov(pJrov) = Rov.data.J.(est_prm.name.l2jname) * lam2J;
%         L2ref(pJref) = Ref.data.J.(est_prm.l2jname) * lam2J;
    end
%     if est_prm.l5j
%         L5rov(pJrov) = Rov.data.J.(est_prm.l5jname) * lam5J;
%         L5ref(pJref) = Ref.data.J.(est_prm.l5jname) * lam5J;
%     end
    if est_prm.d1j                                                         % QZS L1 doppler
        D1rov(pJrov) = Rov.data.J.(est_prm.name.d1jname) * lam1J;
        %         C1ref(pJref) = Ref.data.J.(est_prm.c1jname);
    end
    if est_prm.d2j                                                         % QZS L2 doppler
        D2rov(pJrov) = Rov.data.J.(est_prm.name.d2jname) * lam2J;
        %         C2ref(pJref) = Ref.data.J.(est_prm.c2jname);
    end
    %
%     %--- SBASを抽出
%     if est_prm.c1s
%         c1nameS = est_prm.name.SL1code;
%         C1rov(pSrov) = Rov.data.S.(c1nameS);
%         C1ref(pSref) = Ref.data.S.(c1nameS);
%     end
%     if est_prm.c5s
%         c5nameS = est_prm.name.SL5code;
%         C5rov(pSrov) = Rov.data.S.(c5nameS);
%         C5ref(pSref) = Ref.data.S.(c5nameS);
%     end
%     if est_prm.l1s
%         l1nameS = est_prm.name.SL1phase;
%         L1rov(pSrov) = Rov.data.S.(l1nameS) * lam1S;
%         L1ref(pSref) = Ref.data.S.(l1nameS) * lam1S;
%     end
%     if est_prm.l5s
%         l5nameS = est_prm.name.SL5phase;
%         L5rov(pSrov) = Rov.data.S.(l5nameS) * lam5S;
%         L5ref(pSref) = Ref.data.S.(l5nameS) * lam5S;
%     end
%     
%     if est_prm.c1s || est_prm.l1s
% %         s1nameS = est_prm.name.SL1snr;
% %         S1rov(pSrov) = Rov.data.S.(s1nameS);
% %         S1ref(pSref) = Ref.data.S.(s1nameS);
%         S1rov(pSrov) = Rov.data.S.S1C;
%         S1ref(pSref) = Ref.data.S.S1C;
%     end
%     if est_prm.c5s || est_prm.l5s
% %         s5nameS = est_prm.name.SL5snr;
% %         S5rov(pSrov) = Rov.data.S.(s5nameS);
% %         S5ref(pSref) = Ref.data.S.(s5nameS);
%         S5rov(pSrov) = Rov.data.S.S5X;
%         S5ref(pSref) = Ref.data.S.S5X;
%     end
%     
%     
%     indLLI_OK = ~lliL1rov & ~lliL1ref & ~lliL2rov & ~lliL2ref;
%     indSNRL1_OK = S1rov > est_prm.L1mask & S1ref > est_prm.L1mask;
%     indSNRL2_OK = S2rov > est_prm.L2mask & S2ref > est_prm.L2mask;
%     indSNRL5_OK = S5rov > est_prm.L5mask & S5ref > est_prm.L5mask;
% 
%     
    %--- 使用するデータを決定する
    indall = zeros(MAX_SAT,1);
    % L1 code
    if est_prm.c1g || est_prm.c1j% || est_prm.c1e || est_prm.c1j || est_prm.s1s                                      % GPS,GAL,QZSでL1 codeの使用があるとき
        indC1 = ~isnan(C1rov);% & ~isnan(C1ref) & ind_ele_OK & ~indRej & indLLI_OK & indSNRL1_OK;       % ref, rov両局で記録のある衛星，仰角OKな衛星，強制排除でない衛星を抽出
        prn.r.c1g = find(indC1);
        Data.C1G_rov = C1rov(indC1);
%         Data.C1G_ref = C1ref(indC1);
%         Data.sat_rov.C1G = sat_rov_all(indC1,1:3);
%         Data.sat_ref.C1G = sat_ref_all(indC1,1:3);
        indall = indC1;
    else
        indC1 = ones(MAX_SAT,1);                                           % L1 code 使用しない場合は全部true -->>L1 phase選択用の措置
        prn.r.c1g = [];
        Data.C1G_rov = [];
%         Data.C1G_ref = [];
%         Data.sat_rov.C1G = [];
%         Data.sat_ref.C1G = [];
    end
    
    % L1 phase
    if est_prm.l1g || est_prm.l1j% || est_prm.l1e || est_prm.l1j || est_prm.l1s
        indL1 = ~isnan(L1rov);% & ~isnan(L1ref) & ind_ele_OK & ~indRej & indC1 & indLLI_OK & indSNRL1_OK; % L1 phase と L1 code併用時は双方にデータ記録のある衛星を使う
        prn.r.l1g = find(indL1);                                           % code使用しない場合は，phase記録のある衛星が入る(初期値演算に注意！)
        Data.L1G_rov = L1rov(indL1);
%         Data.L1G_ref = L1ref(indL1);
%         Data.S1G_rov = S1rov(indL1);
%         Data.S1G_ref = S1ref(indL1);
%         Data.sat_rov.L1G = sat_rov_all(indL1,1:3);
%         Data.sat_ref.L1G = sat_ref_all(indL1,1:3);
        indall = indall | indL1;
    else
%         indL1 = [];
        prn.r.l1g = [];
        Data.L1G_rov = [];
%         Data.L1G_ref = [];
%         Data.S1G_rov = [];
%         Data.S1G_ref = [];
%         Data.sat_rov.L1G = [];
%         Data.sat_ref.L1G = [];
    end

    % L1 doppler
    if est_prm.d1g || est_prm.d1j
        indD1 = ~isnan(D1rov);
        prn.r.d1g = find(indD1);
        Data.D1G_rov = D1rov(indD1);
        indall = indall | indD1;
    else
        prn.r.d1g = [];
        Data.D1g_rov = [];
    end
%         
%     % L2 code
    if est_prm.c2g || est_prm.c2j%|| est_prm.c2j                                                   % GPS,QZSでL2 codeの使用があるとき
        indC2 = ~isnan(C2rov); %& ~isnan(C2ref) & ind_ele_OK & ~indRej & indLLI_OK &  indSNRL2_OK;       % ref, rov両局で記録のある衛星，仰角OKな衛星，強制排除でない衛星を抽出
        prn.r.c2g = find(indC2);
        Data.C2G_rov = C2rov(indC2);
% %         Data.C2G_ref = C2ref(indC2);
%         Data.sat_rov.C2G = sat_rov_all(indC2,1:3);
% %         Data.sat_ref.C2G = sat_ref_all(indC2,1:3);
        indall = indall | indC2;
    else
        indC2 = true(MAX_SAT,1);                                           % L2 code 使用しない場合は全部true -->>L2 phase選択用の措置
        prn.r.c2g = [];
        Data.C2G_rov = [];
%         Data.C2G_ref = [];
%         Data.sat_rov.C2G = [];
%         Data.sat_ref.C2G = [];
    end
% 
%     % L2 phase
    if est_prm.l2g || est_prm.l2j%|| est_prm.l2j
        indL2 = ~isnan(L2rov); %& ~isnan(L2ref) & ind_ele_OK & ~indRej & indC2 & indLLI_OK &  indSNRL2_OK; % L2 phase と L2 code併用時は双方にデータ記録のある衛星を使う
        prn.r.l2g = find(indL2);                                           % code使用しない場合は，phase記録のある衛星が入る(初期値演算に注意！)
        Data.L2G_rov = L2rov(indL2);
%         Data.L2G_ref = L2ref(indL2);
%         Data.S2G_rov = S2rov(indC2);
%         Data.S2G_ref = S2ref(indC2);
%         Data.sat_rov.L2G = sat_rov_all(indL2,1:3);
%         Data.sat_ref.L2G = sat_ref_all(indL2,1:3);
        indall = indall | indL2;
    else
% %         indL2 = [];
        prn.r.l2g = [];
        Data.L2G_rov = [];
%         Data.L2G_ref = [];
%         Data.S2G_rov = [];
%         Data.S2G_ref = [];
%         Data.sat_rov.L2G = sat_rov_all(indL2,1:3);
%         Data.sat_ref.L2G = sat_ref_all(indL2,1:3);
    end

    % L2 doppler
    if est_prm.d2g || est_prm.d2j
        indD2 = ~isnan(D2rov);
        prn.r.d2g = find(indD2);
        Data.D2G_rov = D2rov(indD2);
        indall = indall | indD2;
    else
        prn.r.d1g = [];
        Data.D1g_rov = [];
    end

%     
%     % L5 code
%     if est_prm.c5g || est_prm.c5ea || est_prm.c5j || est_prm.c5s                                    % GPS,GAL,QZSでL5 codeの使用があるとき
%         indC5 = ~isnan(C5rov) & ~isnan(C5ref) & ind_ele_OK & ~indRej &  indSNRL5_OK;       % ref, rov両局で記録のある衛星，仰角OKな衛星，強制排除でない衛星を抽出
%         prn.r.c5g = find(indC5);
%         Data.C5G_rov = C5rov(indC5);
%         Data.C5G_ref = C5ref(indC5);
%         Data.sat_rov.C5G = sat_rov_all(indC5,1:3);
%         Data.sat_ref.C5G = sat_ref_all(indC5,1:3);
%         indall = indall | indC5;
%     else
%         indC5 = true(MAX_SAT,1);                                         % L1 code 使用しない場合は全部true -->>L1 phase選択用の措置
%         prn.r.c5g = [];
%         Data.C5G_rov = [];
%         Data.C5G_ref = [];
%         Data.sat_rov.C5G = [];
%         Data.sat_ref.C5G = [];
%     end
%     
%     % L5 phase
%     if est_prm.l5g || est_prm.l5ea || est_prm.l5j || est_prm.l5s
%         indL5 = ~isnan(L5rov) & ~isnan(L5ref) & ind_ele_OK & ~indRej & indC5 &  indSNRL5_OK;  % L1 phase と L1 code併用時は双方にデータ記録のある衛星を使う
%         prn.r.l5g = find(indL5);                                         % code使用しない場合は，phase記録のある衛星が入る(初期値演算に注意！)
%         Data.L5G_rov = L5rov(indL5);
%         Data.L5G_ref = L5ref(indL5);
%         Data.S5G_rov = L5rov(indL5);
%         Data.S5G_ref = L5ref(indL5);
%         Data.sat_rov.L5G = sat_rov_all(indL5,1:3);
%         Data.sat_ref.L5G = sat_ref_all(indL5,1:3);
%         indall = indall | indL5;
%     else
%         indL5 = [];
%         prn.r.l5g = [];
%         Data.L5G_rov = [];
%         Data.L5G_ref = [];
%         Data.S5G_rov = [];
%         Data.S5G_ref = [];
%         Data.sat_rov.L5G = [];
%         Data.sat_ref.L5G = [];
%     end
% 
%     prn.r.all = find(indall);                                            % 使用される全ての衛星，昇順
% 
%     Erov.c1g = ele_rov_all(prn.r.c1g);   Eref.c1g = ele_ref_all(prn.r.c1g);     % 使う衛星の仰角を整理して入れておく
%     Erov.c2g = ele_rov_all(prn.r.c2g);   Eref.c2g = ele_ref_all(prn.r.c2g);
%     Erov.c5g = ele_rov_all(prn.r.c5g);   Eref.c5g = ele_ref_all(prn.r.c5g);
%     Erov.l1g = ele_rov_all(prn.r.l1g);   Eref.l1g = ele_ref_all(prn.r.l1g);
%     Erov.l2g = ele_rov_all(prn.r.l2g);   Eref.l2g = ele_ref_all(prn.r.l2g);
%     Erov.l5g = ele_rov_all(prn.r.l5g);   Eref.l5g = ele_ref_all(prn.r.l5g);
%     Erov.all = ele_rov_all(prn.r.all);   Eref.all = ele_ref_all(prn.r.all);
%     
%     Arov.c1g = azi_rov_all(prn.r.c1g);   Aref.c1g = azi_ref_all(prn.r.c1g);     % 使う衛星の方位角を整理して入れておく
%     Arov.c2g = azi_rov_all(prn.r.c2g);   Aref.c2g = azi_ref_all(prn.r.c2g);
%     Arov.c5g = azi_rov_all(prn.r.c5g);   Aref.c5g = azi_ref_all(prn.r.c5g);
%     Arov.l1g = azi_rov_all(prn.r.l1g);   Aref.l1g = azi_ref_all(prn.r.l1g);
%     Arov.l2g = azi_rov_all(prn.r.l2g);   Aref.l2g = azi_ref_all(prn.r.l2g);
%     Arov.l5g = azi_rov_all(prn.r.l5g);   Aref.l5g = azi_ref_all(prn.r.l5g);
%     Arov.all = azi_rov_all(prn.r.all);   Aref.all = azi_ref_all(prn.r.all);
%     
%     
%     
% %     indC2 = ~isnan(C2rov) & ~isnan(C2ref);
% %     indL2 = ~isnan(L2rov) & ~isnan(L2ref);
% %     indALL = indC1 & indC2 & indL1 & indL2 & ind_ele_OK & ~indRej;
% 
% %     iE = ~isnan(C1rov(201:300)) & ~isnan(C1ref(201:300));              % galileoのみC1Eのある(200番台の)論理インデックス
% %     indC1E = [false(200,1); iE; false(350,1)];
% %     iE = ~isnan(L1rov(201:300)) & ~isnan(L1ref(201:300));              % galileoのみC1Eのある(200番台の)論理インデックス
% %     indL1E = [false(200,1); iE; false(350,1)];
% %     indEOK = indC1E & indL1E;
% %     indALL_GEJ = indALL | indEOK;                                      % C1,L1についてGPS，GAL，QZSともにデータの揃っている論理インデックス
% %                                                                        % GAL利用時，GALILEOについてはC1，L1が揃っているものはOKとする．（L5が無い可能性がある）
% 
% %     indC5G = ~isnan(C5rov) & ~isnan(C5ref);
% %     indL5G = ~isnan(L5rov) & ~isnan(L5ref);
% %     indCL5 = indC5G & indL5G;
% 
% %     Data.C1G_rov = C1rov(indALL_GEJ);
% %     Data.C1G_ref = C1ref(indALL_GEJ);
% %     Data.C2G_rov = C2rov(indALL);
% %     Data.C2G_ref = C2ref(indALL);
% %     Data.L1G_rov = L1rov(indALL_GEJ);
% %     Data.L1G_ref = L1ref(indALL_GEJ);
% %     Data.L2G_rov = L2rov(indALL);
% %     Data.L2G_ref = L2ref(indALL);
% 
% %     Data.C5G_rov = C5rov(indCL5);
% %     Data.C5G_ref = C5ref(indCL5);
% %     Data.L5G_rov = L5rov(indCL5);
% %     Data.L5G_ref = L5ref(indCL5);
% 
% %     prn.r.comG1 = find(indALL_GEJ);
% %     prn.r.comG12 = find(indALL);
% %     prn.r.c1g = prn.r.comG1;
% %     prn.r.l1g = prn.r.comG1;
% %     prn.r.c2g = prn.r.comG12;
% %     prn.r.l2g = prn.r.comG12;
% %     prn.r.c5g = find(indCL5);
% %     prn.r.l5g = prn.r.c5g;
% 
% %     rovele1  = ele_rov_all(prn.r.comG1);
% %     refele1  = ele_ref_all(prn.r.comG1);
% %     rovele12 = ele_rov_all(prn.r.comG12);
% %     refele12 = ele_ref_all(prn.r.comG12);
% %     Erov.c1g = rovele1;   Eref.c1g = refele1;                          % 使う衛星の仰角を整理して入れておく
% %     Erov.c2g = rovele12;   Eref.c2g = refele12;
% %     Erov.l1g = rovele1;   Eref.l1g = refele1;
% %     Erov.l2g = rovele12;   Eref.l2g = refele12;
% %     Erov.comG1 = rovele1;  Eref.comG1 = refele1;
% %     Erov.comG12 = rovele12;  Eref.comG12 = refele12;
% %     Erov.c5g = ele_rov_all(prn.r.c5g);  Eref.c5g = ele_ref_all(prn.r.c5g);
% %     Erov.l5g = ele_rov_all(prn.r.l5g);  Eref.l5g = ele_ref_all(prn.r.l5g);

end
    
    
    
    