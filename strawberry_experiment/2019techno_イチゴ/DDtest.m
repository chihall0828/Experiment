epoch_2=0;
while epoch_2 < 281
    
 epoch_2 = epoch_2 + 1;
 
if  isempty(x_DD)||any(isnan(x_DD)); x_DD=[0;0;0]; end            % xの初期値が空またはNaNが含まれる->原点をセット
% if isempty(R);  R_DD = eye(satnum-1);  end                         % 重み行列なし    ->単位行列セット

    rho_DD=new_SD_3{epoch_2,1}(1,:)-new_SD_3{epoch_2+360,1}(1,:)
    dtsv_DD=new_SD_3{epoch_2,1}(2,:)-new_SD_3{epoch_2+360,1}(2,:)
    

%     for i = 1 : 10
%         tx_DD = x_DD;
% %       H_DD = zeros(,3);
% %       tr = zeros(,1);
% % %     for i=1:32
% % %         rho_DD(i,1)=new_SD_2{
% % %     end
% %     for j=
% %         tr_DD=(SD_3{
% %         H(j,1:3) = ( tx - satxyz )'./ tr(j,1);
% %     end
%     y_DD= rho_DD - tr_DD + CC*dtsv_DD + H_DD(:,1:3)*tx_DD;
%     x_DD = inv(H_DD'*inv(R_DD)*H_DD)*H_DD'*inv(R_DD)*y_DD;
%    
% %     b = tmp(4);                                             % b: 受信機時計誤差推定値
%     if norm(x - tx) < 5e-3                                  % 反復終了判定
%         res = y - H*tmp;                                    % 残差の計算
%         break;
%     end
%     end
 
    
end

