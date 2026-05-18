function V_bus_pu = run_load_flow(Qc_kVAR_array)
    % run_load_flow - Backward-Forward Sweep 조류 계산 (IEEE 33-Bus 방사형 계통)
    % GA/PSO 최적화 루프 내에서 매우 빠른 속도(수 밀리초)로 전압을 계산하기 위한 커스텀 함수입니다.
    %
    % 입력: Qc_kVAR_array (1x32 배열) - Bus 2~33에 설치될 커패시터의 kVAR 용량
    % 출력: V_bus_pu (1x33 배열) - 각 버스의 p.u. 전압 크기

    % 매트랩 작업공간(Workspace) 또는 이전에 계산된 상수들을 메모리에 캐싱하여 속도 최적화
    persistent Z_branch branch_from branch_to P_sch Q_load_base Sbase noBuses order
    
    if isempty(Z_branch)
        % setup_env.m 이 1번 실행되어 base workspace에 데이터가 있다고 가정
        try
            branchData = evalin('base', 'branchData');
            busLoadData = evalin('base', 'busLoadData');
            Sbase = evalin('base', 'Sbase');
            Vbase_LL = evalin('base', 'Vbase_LL');
            noBuses = evalin('base', 'noBuses');
        catch
            error('[에러] 작업 공간에 계통 데이터가 없습니다. 먼저 run(''setup_env.m'')을 실행하세요.');
        end
        
        % 임피던스 p.u. 변환
        Zbase = (Vbase_LL^2) / Sbase;
        R_pu = branchData(:, 3) / Zbase;
        X_pu = branchData(:, 4) / Zbase;
        Z_branch = R_pu + 1i * X_pu;
        
        branch_from = branchData(:, 1);
        branch_to = branchData(:, 2);
        
        % 부하 전력 p.u. 변환 (P_load, Q_load)
        P_sch = busLoadData(:, 2) / Sbase;
        Q_load_base = busLoadData(:, 3) / Sbase;
        
        %% 위상 정렬 (Topological Sort) - 트리를 루트부터 리프까지 순서대로 정렬
        adj = cell(noBuses, 1);
        for i = 1:length(branch_from)
            adj{branch_from(i)}(end+1) = i; % 해당 버스에서 나가는 branch의 인덱스 저장
        end
        
        order = zeros(1, length(branch_from));
        visited = false(1, noBuses);
        visited(1) = true;
        queue = 1;
        idx = 1;
        
        while ~isempty(queue)
            curr = queue(1);
            queue(1) = [];
            branches = adj{curr};
            for i = 1:length(branches)
                b = branches(i);
                nxt = branch_to(b);
                if ~visited(nxt)
                    visited(nxt) = true;
                    order(idx) = b;
                    idx = idx + 1;
                    queue(end+1) = nxt;
                end
            end
        end
    end
    
    %% Q 주입량 업데이트 (커패시터 설치분 반영)
    Q_sch = Q_load_base; % 기본 부하 (Q 요구량)
    if nargin > 0 && ~isempty(Qc_kVAR_array)
        % 커패시터는 무효전력을 공급(-)하여 순 부하(Q_sch)를 감소시킴
        % Qc_kVAR_array는 1x32 배열이므로, 2번 버스부터 끝까지 매핑
        Q_sch(2:end) = Q_sch(2:end) - (Qc_kVAR_array(:) * 1e3) / Sbase; 
    end
    
    %% Backward-Forward Sweep (BFS) 조류 계산 메인 루프
    V = ones(noBuses, 1); % 초기 전압 1.0 p.u. (Flat start)
    tol = 1e-6;           % 수렴 오차
    max_iter = 100;       % 최대 반복 횟수
    
    for iter = 1:max_iter
        V_old = V;
        
        % 1. 등가 전류 주입량 계산 (I = (S/V)* )
        % 부하가 소비하는 방향이 기준이므로 전류 부호 설정
        I_inj = conj((P_sch + 1i * Q_sch) ./ V);
        
        % 2. Backward Sweep: 가지 전류(Branch Currents) 계산
        I_branch = zeros(length(order), 1);
        I_bus = I_inj; 
        for i = length(order):-1:1
            b = order(i);
            tb = branch_to(b);
            I_branch(b) = I_bus(tb);
            fb = branch_from(b);
            I_bus(fb) = I_bus(fb) + I_branch(b);
        end
        
        % 3. Forward Sweep: 전압(Voltages) 업데이트
        for i = 1:length(order)
            b = order(i);
            fb = branch_from(b);
            tb = branch_to(b);
            V(tb) = V(fb) - I_branch(b) * Z_branch(b);
        end
        
        % 4. 수렴 판정
        if max(abs(V - V_old)) < tol
            break;
        end
    end
    
    % 전압의 크기(magnitude)만 1x33 배열로 반환
    V_bus_pu = abs(V)';
end
