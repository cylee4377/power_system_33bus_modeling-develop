% plot_optimization_comparison.m
% GA와 PSO 최적화 결과를 불러와 수렴 곡선 및 전압 프로파일을 시각화합니다.

run('setup_env.m');
noBuses = evalin('base', 'noBuses');

fprintf('============================================================\n');
fprintf('  [결과 비교] GA vs PSO 시각화 중...\n');
fprintf('============================================================\n');

% 데이터 로딩
try
    ga_data = load('GA_result.mat');
    pso_data = load('PSO_result.mat');
catch
    error('결과 파일(GA_result.mat, PSO_result.mat)을 찾을 수 없습니다. 먼저 두 알고리즘을 실행하세요.');
end

% 베이스라인 전압 계산 (모든 커패시터 0)
V_base = run_load_flow(zeros(1, 32));

%% 1. 수렴 곡선 비교 (Convergence Curve)
figure('Name', 'Optimization Convergence Comparison', 'Position', [100 100 800 400], 'Color', 'w');

ga_hist = ga_data.history_bestfval;
pso_hist = pso_data.history_bestfval;

% 초기에 제약조건(전압 등)을 위반하여 부과된 패널티(1e6 이상)는 그래프 스케일을 망치므로 제외
valid_ga = ga_hist(ga_hist < 1e5);
if isempty(valid_ga)
    valid_ga = ga_hist; % 단 1개의 정상 해(비용 < 1e5)도 못 찾았을 경우 원본 그대로 출력
end

valid_pso = pso_hist(pso_hist < 1e5);
if isempty(valid_pso)
    valid_pso = pso_hist;
end

% x축 범위
x_ga = length(ga_hist) - length(valid_ga) + 1 : length(ga_hist);
x_pso = length(pso_hist) - length(valid_pso) + 1 : length(pso_hist);

plot(x_ga, valid_ga, 'b-', 'LineWidth', 2); hold on;
plot(x_pso, valid_pso, 'r-', 'LineWidth', 2);
grid on;

xlabel('Iteration / Generation', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('Best Total Cost ($)', 'FontSize', 11, 'FontWeight', 'bold');
title('GA vs PSO: 수렴 곡선 (Convergence Curve)', 'FontSize', 13);
legend(sprintf('GA (Cost: $%.2f, Time: %.1fs)', ga_data.pure_fval, ga_data.time_s1 + ga_data.time_s2), ...
       sprintf('PSO (Cost: $%.2f, Time: %.1fs)', pso_data.pure_fval, pso_data.time_s1 + pso_data.time_s2), ...
       'Location', 'northeast');

%% 2. 전압 프로파일 비교 (Voltage Profile)
figure('Name', 'Voltage Profile Comparison', 'Position', [150 150 900 450], 'Color', 'w');

bus_idx = 1:noBuses;
plot(bus_idx, V_base, 'k--', 'LineWidth', 1.5); hold on;
plot(bus_idx, ga_data.V_opt, 'b-', 'LineWidth', 2);
plot(bus_idx, pso_data.V_opt, 'r-', 'LineWidth', 2);

% 하한선 및 상한선
yline(0.90, 'r--', '하한 (0.90 p.u.)', 'LineWidth', 1.5, 'LabelHorizontalAlignment', 'left');
yline(1.05, 'g--', '상한 (1.05 p.u.)', 'LineWidth', 1.5, 'LabelHorizontalAlignment', 'left');

grid on;
xlabel('Bus Number', 'FontSize', 11, 'FontWeight', 'bold');
ylabel('Voltage Magnitude (p.u.)', 'FontSize', 11, 'FontWeight', 'bold');
title('전압 프로파일 개선 비교: Baseline vs GA vs PSO', 'FontSize', 13);
legend('Baseline (미설치)', 'GA 최적화', 'PSO 최적화', 'Location', 'southwest');
xlim([1 noBuses]);
ylim([min(V_base)-0.02, 1.06]);

%% 3. 설치 위치 및 용량 요약 출력
fprintf('\n============================================================\n');
fprintf('  [설치 요약] 최적화 알고리즘별 커패시터 설치 위치 및 용량\n');
fprintf('============================================================\n');

fprintf('▶ 유전 알고리즘 (GA) 설치 내역 (총비용: $%.2f)\n', ga_data.pure_fval);
fprintf('   [전압 결과] 최저 전압: %.4f p.u. / 최고 전압: %.4f p.u.\n', min(ga_data.V_opt), max(ga_data.V_opt));
ga_count = 0;
for i = 2:noBuses
    if ga_data.best_kVAR(i-1) > 0
        fprintf('   - Bus %2d : %4d kVAR\n', i, ga_data.best_kVAR(i-1));
        ga_count = ga_count + 1;
    end
end
if ga_count == 0; fprintf('   - 설치된 커패시터 없음\n'); end

fprintf('\n▶ 입자 군집 최적화 (PSO) 설치 내역 (총비용: $%.2f)\n', pso_data.pure_fval);
fprintf('   [전압 결과] 최저 전압: %.4f p.u. / 최고 전압: %.4f p.u.\n', min(pso_data.V_opt), max(pso_data.V_opt));
pso_count = 0;
for i = 2:noBuses
    if pso_data.best_kVAR(i-1) > 0
        fprintf('   - Bus %2d : %4d kVAR\n', i, pso_data.best_kVAR(i-1));
        pso_count = pso_count + 1;
    end
end
if pso_count == 0; fprintf('   - 설치된 커패시터 없음\n'); end
fprintf('============================================================\n');

fprintf('\n[완료] 비교 그래프 2종 생성 및 설치 요약 출력이 완료되었습니다.\n');
