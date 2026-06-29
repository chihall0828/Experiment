function [datastore, x, x_SD, xA, x_SDA, b, All_ele, x_single] = PPSSSD(est_prm, Rnx, Eph, epoch, dimsat, postype, x, x_SD, b, xA)

global message

[data,prn]=data_select_snow2(Rnx,[],[],[],[],[],[],[],[],est_prm);
  
tut = Rnx.time.sow;                                         % 繧ｨ繝昴ャ繧ｯ譎ょ綾(SOW)繧呈ｼ邏・
prn_v = prn.r.c1g;                              % 險倬鹸縺輔ｌ縺ｦ縺・ｋ蜈ｨ陦帶弌prn繧呈歓蜃ｺ(C1)
% prn_v_L1a = prn.r.l1g;                          % 險倬鹸縺輔ｌ縺ｦ縺・ｋ蜈ｨ陦帶弌prn繧呈歓蜃ｺ(L1)

% prn_v_D1a = prn.r.d1g;                          % 險倬鹸縺輔ｌ縺ｦ縺・ｋ蜈ｨ陦帶弌prn繧呈歓蜃ｺ(D1)

prn_v_c2 = prn.r.c2g;                           % 險倬鹸縺輔ｌ縺ｦ縺・ｋ蜈ｨ陦帶弌prn繧呈歓蜃ｺ(C2)
% prn_v_L2a = prn.r.l2g;                          % 險倬鹸縺輔ｌ縺ｦ縺・ｋ蜈ｨ陦帶弌prn繧呈歓蜃ｺ(L2)
% prn_v_D2a = prn.r.d2g;                          % 險倬鹸縺輔ｌ縺ｦ縺・ｋ蜈ｨ陦帶弌prn繧呈歓蜃ｺ(D2)
    
rho_v = data.C1G_rov;                           % C1C縺ｮ蜈ｨ繝・・繧ｿ繧呈歓蜃ｺ
% L1a = data.L1G_rov;                             % L1C縺ｮ蜈ｨ繝・・繧ｿ繧呈歓蜃ｺ L1豕｢髟ｷ縺ｯ縺吶〒縺ｫ荵礼ｮ玲ｸ医∩
% D1a = data.D1G_rov;                             % D1C縺ｮ蜈ｨ繝・・繧ｿ繧呈歓蜃ｺ L1豕｢髟ｷ縺ｯ縺吶〒縺ｫ荵礼ｮ玲ｸ医∩

rho_v_c2 = data.C2G_rov;                        %C2C縺ｮ蜈ｨ繝・・繧ｿ繧呈歓蜃ｺ
% L2a = data.L2G_rov;                             %L2C縺ｮ蜈ｨ繝・・繧ｿ繧呈歓蜃ｺ L2豕｢髟ｷ縺ｯ縺吶〒縺ｫ荵礼ｮ玲ｸ医∩
% D2a = data.D2G_rov;                             % D2C縺ｮ蜈ｨ繝・・繧ｿ繧呈歓蜃ｺ L2豕｢髟ｷ縺ｯ縺吶〒縺ｫ荵礼ｮ玲ｸ医∩

%-----------L1貅門ｙ------------------------------------------------------------------
if est_prm.l1g
    prn_v_L1a = prn.r.l1g;                          % 險倬鹸縺輔ｌ縺ｦ縺・ｋ蜈ｨ陦帶弌prn繧呈歓蜃ｺ(L1)
    L1a = data.L1G_rov;                             % L1C縺ｮ蜈ｨ繝・・繧ｿ繧呈歓蜃ｺ L1豕｢髟ｷ縺ｯ縺吶〒縺ｫ荵礼ｮ玲ｸ医∩
    [prn_v_L1a, L1a]=SetObservables(Rnx, prn_v_L1a, Eph, L1a);
end
%
% ephi = eph_search(Rnx.time, prn_v_L1a, Eph);                                          % 譛驕ｩ縺ｪ繧ｨ繝輔ぉ繝｡繝ｪ繧ｹ縺ｮ謗｢邏｢
% noeph = prn_v_L1a(isnan(ephi));
% if ~isempty(noeph)
%     tmp = strcat('->No eph:', sprintf('%d,', noeph));                       % 繧ｨ繝輔ぉ繝｡繝ｪ繧ｹ縺檎┌縺・｡帶弌PRN繧呈ｼ邏搾ｼ郁｡ｨ遉ｺ逕ｨ・・
%     message = strcat(message, tmp);
% end
% exclude = find( isnan(ephi) | isnan(L1a));                                  % 繧ｨ繝輔ぉ繝｡繝ｪ繧ｹ縺檎┌縺・ｼ梧闘莨ｼ霍晞屬繝・・繧ｿ縺檎┌縺・｡帶弌繧帝勁螟悶☆繧・
% if ~isempty(exclude)
%     prn_v_L1a(exclude) = [];
%     ephi(exclude) = [];
%     L1a(exclude) = [];
% end
%-----------L2貅門ｙ------------------------------------------------------------------
if est_prm.l2g
    prn_v_L2a = prn.r.l2g;                          % 險倬鹸縺輔ｌ縺ｦ縺・ｋ蜈ｨ陦帶弌prn繧呈歓蜃ｺ(L2)
    L2a = data.L2G_rov;                             %L2C縺ｮ蜈ｨ繝・・繧ｿ繧呈歓蜃ｺ L2豕｢髟ｷ縺ｯ縺吶〒縺ｫ荵礼ｮ玲ｸ医∩
    [prn_v_L2a, L2a]=SetObservables(Rnx, prn_v_L2a, Eph, L2a);
end
% ephi = eph_search(Rnx.time, prn_v_L2a, Eph);                                          % 譛驕ｩ縺ｪ繧ｨ繝輔ぉ繝｡繝ｪ繧ｹ縺ｮ謗｢邏｢
% noeph = prn_v_L2a(isnan(ephi));
% if ~isempty(noeph)
%     tmp = strcat('->No eph:', sprintf('%d,', noeph));                       % 繧ｨ繝輔ぉ繝｡繝ｪ繧ｹ縺檎┌縺・｡帶弌PRN繧呈ｼ邏搾ｼ郁｡ｨ遉ｺ逕ｨ・・
%     message = strcat(message, tmp);
% end
% exclude = find( isnan(ephi) | isnan(L2a));                                  % 繧ｨ繝輔ぉ繝｡繝ｪ繧ｹ縺檎┌縺・ｼ梧闘莨ｼ霍晞屬繝・・繧ｿ縺檎┌縺・｡帶弌繧帝勁螟悶☆繧・
% if ~isempty(exclude)
%     prn_v_L2a(exclude) = [];
%     ephi(exclude) = [];
%     L2a(exclude) = [];
% end
%---------------C1,C2貅門ｙ-----------
num =2; 
prn_code =zeros(dimsat,2);
rho =zeros(dimsat,2);
for k=1:length(prn_v)
    prn_code(prn_v(k,1),1)=prn_v(k,1);
    rho(prn_v(k,1),1)=rho_v(k,1);
end
for k=1:length(prn_v_c2)
    prn_code(prn_v_c2(k,1),2)=prn_v_c2(k,1);
    rho(prn_v_c2(k,1),2)=rho_v_c2(k,1);
end   

%-----------D1貅門ｙ------------------------------------------------------------------
if est_prm.d1g
    prn_v_D1a = prn.r.d1g;                          % 險倬鹸縺輔ｌ縺ｦ縺・ｋ蜈ｨ陦帶弌prn繧呈歓蜃ｺ(D1)
    D1a = data.D1G_rov;                             % D1C縺ｮ蜈ｨ繝・・繧ｿ繧呈歓蜃ｺ L1豕｢髟ｷ縺ｯ縺吶〒縺ｫ荵礼ｮ玲ｸ医∩
    [prn_v_D1a, D1a]=SetObservables(Rnx, prn_v_D1a, Eph, D1a);
end
% ephi = eph_search(Rnx.time, prn_v_D1a, Eph);                                          % 譛驕ｩ縺ｪ繧ｨ繝輔ぉ繝｡繝ｪ繧ｹ縺ｮ謗｢邏｢
% noeph = prn_v_D1a(isnan(ephi));
% if ~isempty(noeph)
%     tmp = strcat('->No eph:', sprintf('%d,', noeph));                       % 繧ｨ繝輔ぉ繝｡繝ｪ繧ｹ縺檎┌縺・｡帶弌PRN繧呈ｼ邏搾ｼ郁｡ｨ遉ｺ逕ｨ・・
%     message = strcat(message, tmp);
% end
% exclude = find( isnan(ephi) | isnan(D1a));                                  % 繧ｨ繝輔ぉ繝｡繝ｪ繧ｹ縺檎┌縺・ｼ梧闘莨ｼ霍晞屬繝・・繧ｿ縺檎┌縺・｡帶弌繧帝勁螟悶☆繧・
% if ~isempty(exclude)
%     prn_v_D1a(exclude) = [];
%     ephi(exclude) = [];
%     D1a(exclude) = [];
% end
%-----------D2貅門ｙ------------------------------------------------------------------
if est_prm.d2g
    prn_v_D2a = prn.r.d2g;                          % 險倬鹸縺輔ｌ縺ｦ縺・ｋ蜈ｨ陦帶弌prn繧呈歓蜃ｺ(D2)
    D2a = data.D2G_rov;                             % D2C縺ｮ蜈ｨ繝・・繧ｿ繧呈歓蜃ｺ L2豕｢髟ｷ縺ｯ縺吶〒縺ｫ荵礼ｮ玲ｸ医∩
    [prn_v_D2a, D2a]=SetObservables(Rnx, prn_v_D2a, Eph, D2a);
end
% ephi = eph_search(Rnx.time, prn_v_D2a, Eph);                                          % 譛驕ｩ縺ｪ繧ｨ繝輔ぉ繝｡繝ｪ繧ｹ縺ｮ謗｢邏｢
% noeph = prn_v_D2a(isnan(ephi));
% if ~isempty(noeph)
%     tmp = strcat('->No eph:', sprintf('%d,', noeph));                       % 繧ｨ繝輔ぉ繝｡繝ｪ繧ｹ縺檎┌縺・｡帶弌PRN繧呈ｼ邏搾ｼ郁｡ｨ遉ｺ逕ｨ・・
%     message = strcat(message, tmp);
% end
% exclude = find( isnan(ephi) | isnan(D2a));                                  % 繧ｨ繝輔ぉ繝｡繝ｪ繧ｹ縺檎┌縺・ｼ梧闘莨ｼ霍晞屬繝・・繧ｿ縺檎┌縺・｡帶弌繧帝勁螟悶☆繧・
% if ~isempty(exclude)
%     prn_v_D2a(exclude) = [];
%     ephi(exclude) = [];
%     D2a(exclude) = [];
% end


%縲蜊倡峡貂ｬ菴搾ｼ御ｻｰ隗偵・繧ｹ繧ｯ------------------------------------------------------------------------------------  
rejG = est_prm.reject.G;
x0=x;
b0=b;

[prn_a, rho_a, sat_xyz_a, sat_vel_a, dtsv_a] = sat_posG(Rnx.time, prn_code, Eph, rho, 1, num);%prn縺ｧ謖・ｮ壹＆繧後◆陦帶弌縺ｮ蠎ｧ讓呻ｼ瑚｡帶弌譎りｨ郁ｪ､蟾ｮ繧呈ｱゅａ縺ｦ霑斐＠縺ｾ縺・ 
irejG = ismember(prn_a{1,1}, rejG);                              % 髯､螟冶｡帶弌縺ｫ蟇ｾ縺励※true
iuG = ~irejG;                                               % 菴ｿ逕ｨ陦帶弌縺ｫ蟇ｾ縺励※true

prn_a{1,1} = prn_a{1,1}(iuG);                                         % 菴ｿ逕ｨ陦帶弌縺ｮ繝・・繧ｿ繧呈歓蜃ｺ(C1繝・・繧ｿ)
rho_a{1,1} = rho_a{1,1}(iuG);
sat_xyz_a{1,1} = sat_xyz_a{1,1}(:,iuG);
sat_vel_a{1,1} = sat_vel_a{1,1}(:,iuG);
dtsv_a{1,1} = dtsv_a{1,1}(iuG);   
    
irejG = ismember(prn_a{1,2}, rejG);
iuG = ~irejG;
prn_a{1,2} = prn_a{1,2}(iuG);  %C2繝・・繧ｿ
rho_a{1,2} = rho_a{1,2}(iuG);
sat_xyz_a{2,1} = sat_xyz_a{2,1}(:,iuG);
sat_vel_a{2,1} = sat_vel_a{2,1}(:,iuG);
dtsv_a{1,2} = dtsv_a{1,2}(iuG);    

%   
[x, b, res] = ppls_simple0(sat_xyz_a{1,1}, rho_a{1,1}, dtsv_a{1,1}, x, b, [], [], []);
[ele,azi,ee] = azel(x,sat_xyz_a{1,1});

azi_deg = mod(azi*180/pi, 360);
ele_deg = ele*180/pi;

candidate = ele_deg > est_prm.mask;

ind_block = makeSatelliteRemovalMask( ...
    prn_a{1,1}, azi_deg, ele_deg, candidate, est_prm);

ii = find(candidate & ~ind_block);
prn_u{1,1} = prn_a{1,1}(ii);        %莉ｰ隗偵・繧ｹ繧ｯ菴ｿ逕ｨ縺ｮC1繝・・繧ｿ
rho_u{1,1} = rho_a{1,1}(ii);
sat_xyz_u{1,1} = sat_xyz_a{1,1}(:,ii);  
sat_vel_u{1,1} = sat_vel_a{1,1}(:,ii);
dtsv_u{1,1} = dtsv_a{1,1}(ii);  
ele = ele(ii);

%隕ｳ貂ｬ縺ｧ縺阪◆蜈ｱ騾壹・陦帶弌C1,L1,D1
% [prn_c1,index_rho1_pre,index_carrier1_pre1] = intersect(prn_u{1,1},prn_v_L1a); %C1縺ｨL1縺ｧ隕ｳ貂ｬ縺ｧ縺阪◆蜈ｱ騾壹・陦帶弌
% L1 = L1a(index_carrier1_pre1);
% 
% [prn_c2,index_carrier1_pre2,index_doppler1] = intersect(prn_v_L1a,prn_v_D1a); %L1縺ｨD1縺ｧ隕ｳ貂ｬ縺ｧ縺阪◆蜈ｱ騾壹・陦帶弌
% D1 = D1a(index_doppler1);
% 
% [prn_c,index1,index2]=intersect(prn_c1,prn_c2);
% L1 = L1(index1);
% D1 = D1(index2);
% prn_v_L1 = prn_c;

%譴・搗蜷帙▽縺上▲縺溘ｄ縺､
% [prn_c_pre,index_rho1_pre,index_carrier1_pre] = intersect(prn_u{1,1},prn_v_L1a); %C1縺ｨL1縺ｧ隕ｳ貂ｬ縺ｧ縺阪◆蜈ｱ騾壹・陦帶弌
% [prn_c,index_rho1,index_carrier1] = intersect(prn_c_pre,prn_v_D1a); %C1縺ｨL1縺ｨD1縺ｧ隕ｳ貂ｬ縺ｧ縺阪◆蜈ｱ騾壹・陦帶弌
% prn_v_L1 = prn_c;
% L1 = L1a(index_carrier1_pre);
% D1 = D1a(index_carrier1);

%蜈・
[prn_c,index_rho1,index_carrier1] = intersect(prn_u{1,1},prn_v_L1a); %C1縺ｨL1縺ｧ隕ｳ貂ｬ縺ｧ縺阪◆蜈ｱ騾壹・陦帶弌
prn_v_L1 = prn_c;
L1 = L1a(index_carrier1);

%  
[x2, b2, res2] = ppls_simple0(sat_xyz_a{2,1}, rho_a{1,2}, dtsv_a{1,2}, x0, b0, [], [], []);
[ele2,azi2,ee2] = azel(x2,sat_xyz_a{2,1});

azi2_deg = mod(azi2*180/pi, 360);
ele2_deg = ele2*180/pi;

candidate2 = ele2_deg > est_prm.mask;

ind_block2 = makeSatelliteRemovalMask( ...
    prn_a{1,2}, azi2_deg, ele2_deg, candidate2, est_prm);

iii = find(candidate2 & ~ind_block2);
prn_u{1,2} = prn_a{1,2}(iii);
rho_u{1,2} = rho_a{1,2}(iii);        %莉ｰ隗偵・繧ｹ繧ｯ菴ｿ逕ｨ縺ｮC2繝・・繧ｿ
sat_xyz_u{2,1} = sat_xyz_a{2,1}(:,iii);
sat_vel_u{2,1} = sat_vel_a{2,1}(:,iii);
dtsv_u{1,2} = dtsv_a{1,2}(iii);
ele2 = ele2(iii);
    
[prn_c,index_rho2,index_carrier2] = intersect(prn_u{1,2},prn_v_L2a); %C2縺ｨL2縺ｧ隕ｳ貂ｬ縺ｧ縺阪◆蜈ｱ騾壹・陦帶弌
prn_v_L2 = prn_c;
L2 = L2a(index_carrier2);

%------------蟇ｾ豬∝恟驕・ｻｶ謗ｨ螳夂畑
%     [Md1,Mw1]=mapf_chao(ele);         %chao繝槭ャ繝斐Φ繧ｰ髢｢謨ｰ
%     [Md2,Mw2]=mapf_chao(ele2);
    
t_mode=4;
for k=1:length(prn_u{1,1})
    [trop{1,1}(k,1),tzd1,tzw1]=cal_trop(ele(k),x,sat_xyz_u{1,1}(:,k),t_mode);   %C1縺ｮ陦帶弌謨ｰ蛻・・蟇ｾ豬∝恟驕・ｻｶ謗ｨ螳夐㍼
end
for k=1:length(prn_u{1,2})
    [trop{1,2}(k,1),tzd2,tzw2]=cal_trop(ele2(k),x2,sat_xyz_u{2,1}(:,k),t_mode);   %C2縺ｮ陦帶弌謨ｰ蛻・・蟇ｾ豬∝恟驕・ｻｶ謗ｨ螳夐㍼
end
    
trop{1,3}=trop{1,1}(index_rho1);    %L1縺ｮ陦帶弌謨ｰ蛻・・蟇ｾ豬∝恟驕・ｻｶ謗ｨ螳夐㍼・・1縺ｨ蜷後§陦帶弌蛻・・繝・・繧ｿ・・
trop{1,4}=trop{1,2}(index_rho2);    %L2縺ｮ陦帶弌謨ｰ蛻・・蟇ｾ豬∝恟驕・ｻｶ謗ｨ螳夐㍼・・2縺ｨ蜷後§陦帶弌蛻・・繝・・繧ｿ・・


%-----------------------
[x, b, res, x_SD, SD_A1_1, SD_A1_2, SD_A1_L1, SD_A1_L2, H_SD_L1, H_SD_L2, satnum_L1, satnum_L2, SD_all_L, SD_all_rho, N, N1, N2, N_SD, N1_SD, N2_SD] = ppls_simple_DD_carrier_3(sat_xyz_u, rho_u, dtsv_u, x_SD, x, b, [], trop, [], prn_u, epoch, L1, prn_v_L1, L2, prn_v_L2, est_prm);
% if isempty(xA)
%     xA = x_SD;
% end
xA = x_SD;
B = b;
%------------2驥榊ｷｮ縺ｮ險育ｮ励〒蝗ｺ螳壹☆繧・繧ｨ繝昴ャ繧ｯ逶ｮ縺ｮSD縺ｮ蛟､(xA)縺ｨ蜷・お繝昴ャ繧ｯ豈弱・蜿嶺ｿ｡讖滓凾險郁ｪ､蟾ｮ(B)縺ｮ蛟､繧呈ｼ邏・-------------------------------------   
[x_SDA, SD_all_LA, SD_all_rhoA, x_single] = ppls_simple_DD_carrier_4(sat_xyz_u, rho_u, dtsv_u, x_SD, xA, B, [], trop, [], prn_u, epoch, L1, prn_v_L1, L2, prn_v_L2, est_prm);


% -----------------------------遒ｺ隱咲畑・・ho縺ｨL1縺ｮ謨ｰ・悟渕貅冶｡帶弌)--------------------------------
All_satnum=[length(L1); length(L2); length(rho_u{1,1}); length(rho_u{1,2})];
All_ele=[SD_A1_1(1,8) SD_A1_2(1,8) SD_A1_L1(1,8) SD_A1_L2(1,8)];                             %蝓ｺ貅冶｡帶弌繧定ｨ倬鹸・・ho縺ｨphi・・

%-------------------------------------------------------------------------------------------     
%豈碑ｼ・畑
%     new_SD_2{epoch,1} = NaN(32,8); %[1:莉ｰ隗偵2:陦帶弌蠎ｧ讓凅 3:y蠎ｧ讓・4:z蠎ｧ讓・5:繧ｳ繝ｼ繝・縲6:陦帶弌譎りｨ郁ｪ､蟾ｮ 7:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(c1) 笘・:菴ｿ逕ｨ陦帶弌逡ｪ蜿ｷ]
%     new_SD_2{epoch,2} = NaN(32,8); %[1:莉ｰ隗偵2:陦帶弌蠎ｧ讓凅 3:y蠎ｧ讓・4:z蠎ｧ讓・5:繧ｳ繝ｼ繝・縲6:陦帶弌譎りｨ郁ｪ､蟾ｮ 7:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(c2) 笘・:菴ｿ逕ｨ陦帶弌逡ｪ蜿ｷ]
%     new_SD_5{epoch,1} = NaN(32,9); %[1:莉ｰ隗偵2:陦帶弌蠎ｧ讓凅縲3:y 4:z 5:L1 6:陦帶弌譎りｨ郁ｪ､蟾ｮ 7:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(L1) 笘・:陦帶弌逡ｪ蜿ｷ 9:謨ｴ謨ｰ蛟､繝舌う繧｢繧ｹ]
%     new_SD_5{epoch,2} = NaN(32,9); %[1:莉ｰ隗偵2:陦帶弌蠎ｧ讓凅縲3:y 4:z 5:L2 6:陦帶弌譎りｨ郁ｪ､蟾ｮ 7:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(L2) 笘・:陦帶弌逡ｪ蜿ｷ 9:謨ｴ謨ｰ蛟､繝舌う繧｢繧ｹ]
%
%     new_SD_3{epoch,1} = NaN(32,4); %[1:繧ｳ繝ｼ繝芽｡帶弌髢灘ｷｮrho縲2:陦帶弌譎りｨ郁ｪ､蟾ｮ 3:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(rho1) 笘・:蝓ｺ貅冶｡帶弌莉･螟悶・陦帶弌逡ｪ蜿ｷ(rho1)]
%     new_SD_3{epoch,2} = NaN(32,4); %[1:繧ｳ繝ｼ繝芽｡帶弌髢灘ｷｮrho2縲2:陦帶弌譎りｨ郁ｪ､蟾ｮ2 3:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(rho2) 笘・:蝓ｺ貅冶｡帶弌莉･螟悶・陦帶弌逡ｪ蜿ｷ(rho2)]
%     new_SD_4{epoch,1} = NaN(32,4); %[1:謳ｬ騾∵ｳ｢菴咲嶌L1縲2:陦帶弌譎りｨ郁ｪ､蟾ｮ 3:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(L1) 笘・:蝓ｺ貅冶｡帶弌莉･螟悶・陦帶弌逡ｪ蜿ｷ(L1)]
%     new_SD_4{epoch,2} = NaN(32,4); %[1:謳ｬ騾∵ｳ｢菴咲嶌L2縲2:陦帶弌譎りｨ郁ｪ､蟾ｮ2 3:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(L2) 笘・:蝓ｺ貅冶｡帶弌莉･螟悶・陦帶弌逡ｪ蜿ｷ(L2)]
%
%     new_SD_6{epoch,1} = NaN(32,4); %KF莉倥″莠碁㍾蟾ｮ險育ｮ礼畑縺ｮnew_SD_3
%     new_SD_6{epoch,2} = NaN(32,4);
%     new_SD_7{epoch,1} = NaN(32,4); %KF莉倥″莠碁㍾蟾ｮ險育ｮ礼畑縺ｮnew_SD_4
%     new_SD_7{epoch,2} = NaN(32,4);

Sat_RhoSD{1,1} = NaN(dimsat,8); %[1:莉ｰ隗偵2:陦帶弌蠎ｧ讓凅 3:y蠎ｧ讓・4:z蠎ｧ讓・5:繧ｳ繝ｼ繝・縲6:陦帶弌譎りｨ郁ｪ､蟾ｮ 7:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(c1) 笘・:菴ｿ逕ｨ陦帶弌逡ｪ蜿ｷ]
Sat_RhoSD{1,2} = NaN(dimsat,8); %[1:莉ｰ隗偵2:陦帶弌蠎ｧ讓凅 3:y蠎ｧ讓・4:z蠎ｧ讓・5:繧ｳ繝ｼ繝・縲6:陦帶弌譎りｨ郁ｪ､蟾ｮ 7:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(c2) 笘・:菴ｿ逕ｨ陦帶弌逡ｪ蜿ｷ]
Sat_PhiSD{1,1} = NaN(dimsat,9); %[1:莉ｰ隗偵2:陦帶弌蠎ｧ讓凅縲3:y 4:z 5:L1 6:陦帶弌譎りｨ郁ｪ､蟾ｮ 7:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(L1) 笘・:陦帶弌逡ｪ蜿ｷ 9:謨ｴ謨ｰ蛟､繝舌う繧｢繧ｹ]
Sat_PhiSD{1,2} = NaN(dimsat,9); %[1:莉ｰ隗偵2:陦帶弌蠎ｧ讓凅縲3:y 4:z 5:L2 6:陦帶弌譎りｨ郁ｪ､蟾ｮ 7:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(L2) 笘・:陦帶弌逡ｪ蜿ｷ 9:謨ｴ謨ｰ蛟､繝舌う繧｢繧ｹ]
        
RhoSD{1,1} = NaN(dimsat,4); %[1:繧ｳ繝ｼ繝芽｡帶弌髢灘ｷｮrho縲2:陦帶弌譎りｨ郁ｪ､蟾ｮ 3:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(rho1) 笘・:蝓ｺ貅冶｡帶弌莉･螟悶・陦帶弌逡ｪ蜿ｷ(rho1)]
RhoSD{1,2} = NaN(dimsat,4); %[1:繧ｳ繝ｼ繝芽｡帶弌髢灘ｷｮrho2縲2:陦帶弌譎りｨ郁ｪ､蟾ｮ2 3:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(rho2) 笘・:蝓ｺ貅冶｡帶弌莉･螟悶・陦帶弌逡ｪ蜿ｷ(rho2)]
PhiSD{1,1} = NaN(dimsat,4); %[1:謳ｬ騾∵ｳ｢菴咲嶌L1縲2:陦帶弌譎りｨ郁ｪ､蟾ｮ 3:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(L1) 笘・:蝓ｺ貅冶｡帶弌莉･螟悶・陦帶弌逡ｪ蜿ｷ(L1)]
PhiSD{1,2} = NaN(dimsat,4); %[1:謳ｬ騾∵ｳ｢菴咲嶌L2縲2:陦帶弌譎りｨ郁ｪ､蟾ｮ2 3:陦帶弌縺ｨ蜿嶺ｿ｡讖溘・繝弱Ν繝(L2) 笘・:蝓ｺ貅冶｡帶弌莉･螟悶・陦帶弌逡ｪ蜿ｷ(L2)]

RSDKF{1,1} = NaN(dimsat,4); %KF莉倥″莠碁㍾蟾ｮ險育ｮ礼畑縺ｮRhoSD
RSDKF{1,2} = NaN(dimsat,4);
PSDKF{1,1} = NaN(dimsat,4); %KF莉倥″莠碁㍾蟾ｮ險育ｮ礼畑縺ｮPhiSD    
PSDKF{1,2} = NaN(dimsat,4);

for i=1:length(prn_u{1,1})
    Sat_RhoSD{1,1}(SD_A1_1(i,8),:) = SD_A1_1(i,:);                     %荳驥榊ｷｮ縺ｨ繧句燕縺ｮ蛟､
end
for i=1:length(prn_u{1,2})
    Sat_RhoSD{1,2}(SD_A1_2(i,8),:) = SD_A1_2(i,:);                     %荳驥榊ｷｮ縺ｨ繧句燕縺ｮ蛟､
end


for i=1:length(prn_u{1,1})-1
    RhoSD{1,1}(SD_all_rho{1,1}(i,4),:) = SD_all_rho{1,1}(i,:);             %莠後▽縺ｮ陦帶弌・亥渕貅冶｡帶弌縺ｨ縺昴・莉厄ｼ峨ｒ蠑輔＞縺殲ho
    RSDKF{1,1}(SD_all_rhoA{1,1}(i,4),:) = SD_all_rhoA{1,1}(i,:);             %莠後▽縺ｮ陦帶弌・亥渕貅冶｡帶弌縺ｨ縺昴・莉厄ｼ峨ｒ蠑輔＞縺殲ho
end
for i=1:length(prn_u{1,2})-1
    RhoSD{1,2}(SD_all_rho{1,2}(i,4),:) = SD_all_rho{1,2}(i,:);             %莠後▽縺ｮ陦帶弌・亥渕貅冶｡帶弌縺ｨ縺昴・莉厄ｼ峨ｒ蠑輔＞縺殲ho
    RSDKF{1,2}(SD_all_rhoA{1,2}(i,4),:) = SD_all_rhoA{1,2}(i,:);             %莠後▽縺ｮ陦帶弌・亥渕貅冶｡帶弌縺ｨ縺昴・莉厄ｼ峨ｒ蠑輔＞縺殲ho
end

for i=1:satnum_L1
    Sat_PhiSD{1,1}(SD_A1_L1(i,8),:) = SD_A1_L1(i,:);                     %荳驥榊ｷｮ縺ｨ繧句燕縺ｮ蛟､
end
for i=1:satnum_L2
    Sat_PhiSD{1,2}(SD_A1_L2(i,8),:) = SD_A1_L2(i,:);                     %荳驥榊ｷｮ縺ｨ繧句燕縺ｮ蛟､
end

for i=1:satnum_L1-1
    PhiSD{1,1}(SD_all_L{1,1}(i,4),:)=SD_all_L{1,1}(i,:);                 %莠後▽縺ｮ陦帶弌・亥渕貅冶｡帶弌縺ｨ縺昴・莉・繧貞ｼ輔＞縺櫚1
    PSDKF{1,1}(SD_all_LA{1,1}(i,4),:)=SD_all_LA{1,1}(i,:);                 %莠後▽縺ｮ陦帶弌・亥渕貅冶｡帶弌縺ｨ縺昴・莉・繧貞ｼ輔＞縺櫚1
end
for i=1:satnum_L2-1
    PhiSD{1,2}(SD_all_L{1,2}(i,4),:)=SD_all_L{1,2}(i,:);                 %莠後▽縺ｮ陦帶弌・亥渕貅冶｡帶弌縺ｨ縺昴・莉・繧貞ｼ輔＞縺櫚1
    PSDKF{1,2}(SD_all_LA{1,2}(i,4),:)=SD_all_LA{1,2}(i,:);                 %莠後▽縺ｮ陦帶弌・亥渕貅冶｡帶弌縺ｨ縺昴・莉・繧貞ｼ輔＞縺櫚1
end

for i=1:2
    datastore{1,i}=Sat_RhoSD{1,i};
    datastore{2,i}=Sat_PhiSD{1,i};
    datastore{3,i}=RhoSD{1,i};
    datastore{4,i}=PhiSD{1,i};
    datastore{5,i}=RSDKF{1,i};
    datastore{6,i}=PSDKF{1,i};
end

% if postype==2
%     xA=x_SDA;
% end






function ind_remove = makeSatelliteRemovalMask(prn_list, azi_deg, ele_deg, candidate, est_prm)

    ind_remove = false(size(ele_deg));

    if ~isfield(est_prm, 'block') || ~est_prm.block.enable
        return
    end

    mode = "sector";
    if isfield(est_prm.block, 'mode')
        mode = string(est_prm.block.mode);
    end

    switch mode

        case "sector"
            ind_remove = candidate & ...
                azi_deg >= est_prm.block.az_min & ...
                azi_deg <= est_prm.block.az_max & ...
                ele_deg <= est_prm.block.ele_max;

        case "uniform"

            candidate_idx = find(candidate);
            n_candidate = numel(candidate_idx);

            % Keep the highest-elevation satellite unless explicitly disabled.
            % The epoch-difference DD/KF part uses this satellite as the
            % reference satellite, so removing it can make the update unstable.
            removal_candidate_idx = candidate_idx;
            protect_reference = true;
            if isfield(est_prm.block, 'uniform') && isfield(est_prm.block.uniform, 'protect_reference')
                protect_reference = logical(est_prm.block.uniform.protect_reference);
            end
            if protect_reference && ~isempty(candidate_idx)
                [~, ref_local_idx] = max(ele_deg(candidate_idx));
                ref_idx = candidate_idx(ref_local_idx);
                removal_candidate_idx(removal_candidate_idx == ref_idx) = [];
            end
            n_removal_candidate = numel(removal_candidate_idx);                            %仰角の条件を満たす衛星の数

            % 最低限残す衛星数
            min_keep = 5;
            if isfield(est_prm.block, 'uniform') && isfield(est_prm.block.uniform, 'min_keep')
                min_keep = est_prm.block.uniform.min_keep;
            end

            % 方位角遮蔽と同じ数だけ落とすかどうか
            match_sector_count = true;
            if isfield(est_prm.block, 'uniform') && isfield(est_prm.block.uniform, 'match_sector_count')
                match_sector_count = logical(est_prm.block.uniform.match_sector_count);
            end

            if match_sector_count
                sector_remove = candidate & ...
                    azi_deg >= est_prm.block.az_min & ...
                    azi_deg <= est_prm.block.az_max & ...
                    ele_deg <= est_prm.block.ele_max;

                n_remove = sum(sector_remove);
            else
                n_remove = est_prm.block.uniform.remove_count;
            end

            % 落としすぎ防止
            n_remove = min([n_remove, max(0, n_candidate - min_keep), n_removal_candidate]);

            if n_remove <= 0
                return
            end

            % 方位角順に並べる
            [~, sort_idx] = sort(azi_deg(removal_candidate_idx));
            candidate_sorted = removal_candidate_idx(sort_idx);

            % 等間隔に落とす位置を決める
            remove_pos = floor((0:n_remove-1) * n_removal_candidate / n_remove) + 1;

            % seedで少しずらす
            seed = 1;
            if isfield(est_prm.block, 'uniform') && isfield(est_prm.block.uniform, 'seed')
                seed = est_prm.block.uniform.seed;
            end

            shift = mod(seed - 1, n_removal_candidate);
            remove_pos = mod(remove_pos + shift - 1, n_removal_candidate) + 1;

            remove_idx = candidate_sorted(remove_pos);

            ind_remove(remove_idx) = true;

        otherwise
            error('Unknown est_prm.block.mode: %s', mode);
    end

end

end