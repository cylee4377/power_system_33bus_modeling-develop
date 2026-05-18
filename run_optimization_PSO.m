function run_optimization_PSO()
    % run_optimization_PSO - 2단계 계층적 입자 군집 최적화(PSO) 기반 커패시터 최적 배치
    %
    % [Stage 1] Binary GA: 32개 모선 중 최적 '위치'를 알고리즘이 스스로 선정
    %           (PSO는 이진 탐색에 부적합하므로 Stage 1은 GA를 공통으로 활용)
    % [Stage 2] Continuous PSO: Stage 1이 찾은 위치에 최적 '용량'을 결정
    
    fprintf('============================================================\n');
    fprintf('  [최적화 시작] 2단계 입자 군집 최적화 (PSO) 실행 중...\n');
    fprintf('============================================================\n');
    
    %% 1. 환경 초기화
    evalin('base', 'setup_env;');
    noBuses = evalin('base', 'noBuses');
    
    % 수렴 기록용 배열
    history_bestfval = [];
    
    % ================================================================
    %% [Stage 1] Binary GA (공통) - 최적 설치 위치 탐색
    % ================================================================
    fprintf('\n--- [Stage 1] 최적 커패시터 위치 탐색 중 (Binary GA)... ---\n');
    
    nvars_s1 = 32;
    lb_s1    = zeros(1, nvars_s1);
    ub_s1    = ones(1, nvars_s1);
    intcon_s1 = 1:nvars_s1;
    
    history_bestfval_s1 = [];
    
    init_pop_s1 = zeros(300, nvars_s1);
    for i = 1:300
        num_on = randi([1, 5]);
        on_idx = randperm(nvars_s1, num_on);
        init_pop_s1(i, on_idx) = 1;
    end
    
    opts_s1 = optimoptions('ga', ...
        'PopulationSize', 300, ...
        'MaxGenerations', 400, ...
        'MaxStallGenerations', 200, ...
        'FunctionTolerance', 1e-6, ...
        'InitialPopulationMatrix', init_pop_s1, ...
        'Display', 'iter', ...
        'OutputFcn', @myOutputFcn_s1);
    
    tic;
    [loc_x, ~, ~, ~] = ga(@stage1_location_fitness, nvars_s1, [], [], [], [], lb_s1, ub_s1, [], intcon_s1, opts_s1);
    time_s1 = toc;
    
    loc_binary   = round(loc_x);
    selected_idx  = find(loc_binary == 1);
    selected_buses = selected_idx + 1;
    
    fprintf('\n[Stage 1 완료] 최적 위치 탐색 결과:\n');
    fprintf('  선정된 모선: Bus %s (총 %d대)\n', num2str(selected_buses), length(selected_buses));
    fprintf('  Stage 1 소요 시간: %.2f 초\n', time_s1);
    
    % ================================================================
    %% [Stage 2] Continuous PSO - 최적 용량 탐색
    % ================================================================
    fprintf('\n--- [Stage 2] 최적 커패시터 용량 탐색 중 (Continuous PSO)... ---\n');
    
    nvars_s2 = length(selected_idx);
    lb_s2    = zeros(1, nvars_s2);
    ub_s2    = 3000 * ones(1, nvars_s2);
    
    init_swarm_s2 = zeros(300, nvars_s2);
    for i = 1:300
        init_swarm_s2(i, :) = randi([500, 3000], 1, nvars_s2);
    end
    
    opts_s2 = optimoptions('particleswarm', ...
        'SwarmSize', 300, ...
        'MaxIterations', 1200, ...
        'MaxStallIterations', 400, ...
        'FunctionTolerance', 1e-6, ...
        'InitialSwarmMatrix', init_swarm_s2, ...
        'Display', 'iter', ...
        'OutputFcn', @myOutputFcn_s2);
    
    obj_s2 = @(x) stage2_sizing_fitness(x, selected_idx);
    
    tic;
    [best_x, fval, ~, ~] = particleswarm(obj_s2, nvars_s2, lb_s2, ub_s2, opts_s2);
    time_s2 = toc;
    
    %% 결과 정리 및 저장
    best_kVAR_reduced = round(best_x / 50) * 50;
    
    best_kVAR = zeros(1, 32);
    best_kVAR(selected_idx) = best_kVAR_reduced;
    
    cap_kVAR_all = zeros(1, noBuses);
    cap_kVAR_all(2:end) = best_kVAR;
    
    pure_fval = objective_cost(best_kVAR);
    
    fprintf('\n============================================================\n');
    fprintf('  [최종 결과] 2단계 PSO 최적화 완료\n');
    fprintf('============================================================\n');
    fprintf('  최소 총 비용(순수 설치비): $%.2f\n', pure_fval);
    fprintf('  Stage 1 소요: %.2f 초 | Stage 2 소요: %.2f 초\n', time_s1, time_s2);
    
    fprintf('\n  [설치 내역]\n');
    install_count = 0;
    for i = 2:noBuses
        if cap_kVAR_all(i) > 0
            fprintf('   - Bus %2d: %4d kVAR\n', i, cap_kVAR_all(i));
            install_count = install_count + 1;
        end
    end
    if install_count == 0; fprintf('   - 설치된 커패시터 없음\n'); end
    
    % CSV 저장
    Bus = (1:noBuses)';
    Capacity_kVAR = cap_kVAR_all';
    T = table(Bus, Capacity_kVAR);
    writetable(T, 'cap_config_PSO_best.csv');
    
    % 조류 계산으로 최종 전압 확인
    V_opt = run_load_flow(best_kVAR);
    fprintf('  최저 전압: %.4f p.u. / 최고 전압: %.4f p.u.\n', min(V_opt), max(V_opt));
    
    save('PSO_result.mat', 'best_x', 'best_kVAR', 'pure_fval', 'history_bestfval', ...
         'time_s1', 'time_s2', 'selected_buses', 'V_opt');
    fprintf('\n[저장 완료] cap_config_PSO_best.csv 및 PSO_result.mat\n');
    
    %% OutputFcn 중첩 함수들
    function [state, options, optchanged] = myOutputFcn_s1(options, state, flag)
        optchanged = false;
        if strcmp(flag, 'iter') || strcmp(flag, 'init')
            history_bestfval_s1(end+1) = min(state.Score);
        end
    end
    
    function stop = myOutputFcn_s2(optimValues, state)
        stop = false;
        if strcmp(state, 'iter') || strcmp(state, 'init')
            history_bestfval(end+1) = optimValues.bestfval;
        end
    end
end
