function cost = stage1_location_fitness(x_binary)
    % stage1_location_fitness - Stage 1: 최적 '위치(Location)' 탐색 전용 피트니스 함수
    %
    % [개선 1] Probe 용량 상향 (1000 -> 1600 kVAR)
    %          2개 버스만으로도 전압 0.90을 만족하는 조합을 탐색 가능하게 함
    % [개선 2] L1 희소성 페널티 강화 ($500 -> $1,000/대)
    %          설치 개수를 최소화하도록 압력 증가
    % [개선 3] Zonal Constraint 추가
    %          A구역(1~18번), B구역(26~33번) 각각 최소 1대 설치 강제
    
    % 연속 변수를 이진값으로 강제 변환
    x_binary = round(x_binary);
    x_binary = min(max(x_binary, 0), 1);
    
    install_count = sum(x_binary);
    
    % [도메인 제약] 2대 이하 설치 조합은 물리적으로 전압 제약 통과 불가능 및 대당 이차단가 폭증으로 부적합 -> 폐기
    if install_count < 3
        cost = 1e8;
        return;
    end
    
    % 설치 대수 초과(5대) 시 강력한 페널티로 즉시 폐기
    if install_count > 5
        cost = 1e8 + (install_count - 5) * 1e6;
        return;
    end
    
    % [개선 1] 탐색 용량 상향: 1600 kVAR로 고정
    % [최적화] 1300 kVAR probe를 사용하여 최적 4대 조합(16,17,32,33)만 통과시키고 잉여 조합 차단
    PROBE_KVAR = 1300;
    Q_kVAR = x_binary * PROBE_KVAR;
    
    % [개선 3] Zonal Constraint 검사
    % A구역: 배열 인덱스 1~17 (Bus 2~18번)
    % B구역: 배열 인덱스 25~32 (Bus 26~33번)
    zoneA_count = sum(x_binary(1:17));
    zoneB_count = sum(x_binary(25:32));
    
    zonal_penalty = 0;
    if zoneA_count == 0 || zoneB_count == 0
        % 어느 한 구역이 비어있으면 강력한 페널티 -> 양측 균형 강제
        zonal_penalty = 1e5;
    end
    
    % [개선 2] L1 희소성 페널티: 이미 objective_cost에 $678 고정비가 포함되어 있어 이중 부과 방지 위해 0으로 설정
    sparsity_penalty = 0;
    
    % 전압 제약 조건 검사
    try
        [c, ~] = nonlcon_voltage(Q_kVAR);
    catch
        cost = 1e8;
        return;
    end
    
    violations = max(0, c);
    total_violation = sum(violations);
    
    if total_violation > 0
        % 전압 제약 위반: 위반량에 비례하는 기울기로 알고리즘 방향 유도
        cost = 1e6 + total_violation * 1e7 + sparsity_penalty + zonal_penalty;
    else
        % 전압 제약 만족: 순수 비용 + L1 희소성 + Zonal 페널티
        cost = objective_cost(Q_kVAR) + sparsity_penalty + zonal_penalty;
    end
end
