function run_optimization_GA()
    % run_optimization_GA - 2단계 계층적 유전 알고리즘(GA) 기반 커패시터 최적 배치
    %
    % [Stage 1] Binary GA: 32개 모선 중 최적 '위치'를 알고리즘이 스스로 선정
    % [Stage 2] Continuous GA: Stage 1이 찾은 위치에 최적 '용량'을 결정
    
    fprintf('============================================================\n');
    fprintf('  [최적화 시작] 2단계 유전 알고리즘 (GA) 실행 중...\n');
    fprintf('============================================================\n');
    
    %% 1. 환경 초기화
    evalin('base', 'setup_env;');
    noBuses = evalin('base', 'noBuses');
    
    % 수렴 기록용 배열 (Stage 1, Stage 2 각각)
    history_bestfval_s1 = [];
    history_bestfval    = [];
    
    % ================================================================
    %% [Stage 1] Binary GA - 최적 설치 위치 탐색
    % ================================================================
    fprintf('\n--- [Stage 1] 최적 커패시터 위치 탐색 중 (Binary GA)... ---\n');
    
    nvars_s1 = 32;              % 모선 32개 각각에 대한 이진 변수
    lb_s1    = zeros(1, nvars_s1);
    ub_s1    = ones(1, nvars_s1);
    intcon_s1 = 1:nvars_s1;    % 모든 변수를 정수(0 또는 1)로 제약
    
    % Stage 1 초기 집단: 1~5개 모선을 무작위로 활성화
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
    
    % Stage 1 결과: 설치할 모선 인덱스 추출
    loc_binary = round(loc_x);
    selected_idx = find(loc_binary == 1); % 배열 인덱스 (1~32)
    selected_buses = selected_idx + 1;    % 실제 버스 번호 (2~33)
    
    fprintf('\n[Stage 1 완료] 최적 위치 탐색 결과:\n');
    fprintf('  선정된 모선: Bus %s (총 %d대)\n', num2str(selected_buses), length(selected_buses));
    fprintf('  Stage 1 소요 시간: %.2f 초\n', time_s1);
    
    % ================================================================
    %% [Stage 2] Continuous GA - 최적 용량 탐색
    % ================================================================
    fprintf('\n--- [Stage 2] 최적 커패시터 용량 탐색 중 (Continuous GA)... ---\n');
    
    nvars_s2 = length(selected_idx);   % Stage 1에서 선정된 모선 수
    lb_s2    = zeros(1, nvars_s2);     % 최소 0 kVAR
    ub_s2    = 3000 * ones(1, nvars_s2); % 최대 3000 kVAR
    
    % Stage 2 초기 집단: 선정된 모선에 1000~3000 kVAR 무작위 할당
    init_pop_s2 = zeros(300, nvars_s2);
    for i = 1:300
        init_pop_s2(i, :) = randi([500, 3000], 1, nvars_s2);
    end
    
    opts_s2 = optimoptions('ga', ...
        'PopulationSize', 300, ...
        'MaxGenerations', 1200, ...
        'MaxStallGenerations', 400, ...
        'FunctionTolerance', 1e-6, ...
        'InitialPopulationMatrix', init_pop_s2, ...
        'Display', 'iter', ...
        'OutputFcn', @myOutputFcn_s2);
    
    obj_s2 = @(x) stage2_sizing_fitness(x, selected_idx);
    
    tic;
    [best_x, fval, ~, ~] = ga(obj_s2, nvars_s2, [], [], [], [], lb_s2, ub_s2, [], [], opts_s2);
    time_s2 = toc;
    
    %% 결과 정리 및 저장
    best_kVAR_reduced = round(best_x / 50) * 50;
    
    best_kVAR = zeros(1, 32);
    best_kVAR(selected_idx) = best_kVAR_reduced;
    
    cap_kVAR_all = zeros(1, noBuses);
    cap_kVAR_all(2:end) = best_kVAR;
    
    % 순수 비용 산출 (가상 페널티 제거)
    pure_fval = objective_cost(best_kVAR);
    
    fprintf('\n============================================================\n');
    fprintf('  [최종 결과] 2단계 GA 최적화 완료\n');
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
    writetable(T, 'cap_config_GA_best.csv');
    
    % 조류 계산으로 최종 전압 확인
    V_opt = run_load_flow(best_kVAR);
    fprintf('  최저 전압: %.4f p.u. / 최고 전압: %.4f p.u.\n', min(V_opt), max(V_opt));
    
    % Stage 2의 history를 통합 수렴 기록으로 사용
    history_bestfval = history_bestfval_s1;
    
    save('GA_result.mat', 'best_x', 'best_kVAR', 'pure_fval', 'history_bestfval', ...
         'time_s1', 'time_s2', 'selected_buses', 'V_opt');
    fprintf('\n[저장 완료] cap_config_GA_best.csv 및 GA_result.mat\n');
    
    %% OutputFcn 중첩 함수들
    function [state, options, optchanged] = myOutputFcn_s1(options, state, flag)
        optchanged = false;
        if strcmp(flag, 'iter') || strcmp(flag, 'init')
            history_bestfval_s1(end+1) = min(state.Score);
        end
    end
    
    function [state, options, optchanged] = myOutputFcn_s2(options, state, flag)
        optchanged = false;
        if strcmp(flag, 'iter') || strcmp(flag, 'init')
            history_bestfval(end+1) = min(state.Score);
        end
    end
end
