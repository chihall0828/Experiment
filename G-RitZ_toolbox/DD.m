function [x_DD]=DD(epoch_2, x_DD, new_SD_3, new_H_SD)
%UNTITLED2 この関数の概要をここに記述
%   詳細説明をここに記述
% if  isempty(x_DD)||any(isnan(x_DD)); x_DD=[0;0;0]; end            % xの初期値が空またはNaNが含まれる->原点をセット


  rho_dtsv_DD_nan{epoch_2,1}=new_SD_3{epoch_2,1}-new_SD_3{epoch_2+360,1}; %rho:{}(:,1), dtsv:{}(:,2)
 
  rho_DD_nan{epoch_2,1}(:,1)=rho_dtsv_DD_nan{epoch_2,1}(:,1);
  rho_DD = rho_DD_nan{epoch_2,1}(~isnan(rho_DD_nan{epoch_2,1}));            %rho_DD
  
  dtsv_DD_nan{epoch_2,1}(:,1)=rho_dtsv_DD_nan{epoch_2,1}(:,2);
  dtsv_DD = dtsv_DD_nan{epoch_2,1}(~isnan(dtsv_DD_nan{epoch_2,1})); %epoch-(epoch+360)

  
    H_DD_nan=new_H_SD{epoch_2,1}-new_H_SD{epoch_2+360};
    H_DD_nnan=rmmissing(H_DD_nan);
    H_DD=H_DD_nnan(:,1:3);
    R_DD = eye(length(rho_DD));                          % 重み行列なし    ->単位行列セット

    for i = 1 : 10
        tx_DD = x_DD;
%       H_DD = zeros(,3);
%       tr = zeros(,1);
% %     for i=1:32
% %         rho_DD(i,1)=new_SD_2{
% %     end
%     for j=1:length(rho_DD)
%         tr_DD=(SD_3{
%         H(j,1:3) = ( tx - satxyz )'./ tr(j,1);
%     end

    y_DD= rho_DD + H_DD(:,1:3)*tx_DD;
    x_DD = inv(H_DD'*inv(R_DD)*H_DD)*H_DD'*inv(R_DD)*y_DD;
   
%     b = tmp(4);                                             % b: 受信機時計誤差推定値
    if norm(x_DD - tx_DD) < 5e-3                                  % 反復終了判定
        res_DD = y_DD - H_DD*x_DD;                                    % 残差の計算
        break;
    end
    end
    

end

