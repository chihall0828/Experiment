function D_ellipse(location)
p=0.95;
fp = {'FontName', 'Arial','FontWeight','bold'} ;
 
%データ生成
% location=-5+10*rand(20,2);
% location=Result.lspp.pos_RTKhikaku(1:41,1:2);
 
%95%等確率楕円用パラメータ
means=mean(location);
covariance=cov(location);
[V,D]=eig(covariance);
 
if D(1,1)>D(2,2)
    A(1,1)=D(1,1); A(1,2)=D(2,2);
    B(:,1)=V(:,1); B(:,2)=V(:,2);
else
    A(1,2)=D(1,1); A(1,1)=D(2,2);
    B(:,2)=V(:,1); B(:,1)=V(:,2);
end
 
c=sqrt(icdf('Chisquare',p,2));
w=2*c*sqrt(A(1,1));
h=2*c*sqrt(A(1,2));
theta=atan(covariance(1,2)/covariance(1,1));
    
a=w/2;b=h/2;
t=-pi:0.1:pi+0.1;
n=length(t);
x0=means(:,1);y0=means(:,2);
c=[x0*ones(1,n);y0*ones(1,n)];
x1=[a*cos(t); b*sin(t)];
R=[cos(theta) -sin(theta); sin(theta) cos(theta)];
X=R*x1+c;
 
%グラフ作成
figure();
scatter(location(1:41,1), location(1:41,2),60, 'filled', 'MarkerFaceColor','k'); hold on;
fill(X(1,:),X(2,:),'k','FaceAlpha',0.1, 'LineStyle','none'); hold on
 
%長軸の描画/式の表示
x2=-10:0.1:10;
y2=tan(theta)*x2+(means(:,2)-(tan(theta)*means(:,1)));
plot(x2,y2,'k:'); hold on
str = {sprintf('y = %.2fx + %.2f',tan(theta),means(:,2)-(tan(theta)*means(:,1)))};
text(3,8,str,fp{:},'Fontsize', 10,'HorizontalAlignment', 'center')
 
%軸などの設定
xlim([-10 10])
ylim([-10 10])
xticks(-10:5:10)
yticks(-10:5:10)
xlabel('x', fp{:}, 'fontsize', 18) 
ylabel('y', fp{:}, 'fontsize', 18) 
ax = gca;
ax.XAxis(1).Color = [0 0 0];
daspect([1 1 1])
set(gca,'FontWeight','bold'); 
set(gca,'FontSize',14); 
set(gca,'linewidth',1.5);
box on;
 
title('95%等確率楕円',fp{:},'fontsize', 20)
%  
% %画像として保存
% cd figure
% saveas(gcf,'95%ellipse','png')
% cd ..