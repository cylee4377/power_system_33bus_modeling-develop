function cost = stage2_sizing_fitness(x_sizing, selected_idx)
    % stage2_sizing_fitness - Stage 2: 최적 '용량(Sizing)' 탐색 전용 피트니스 함수
    %
    % [B안 적용] Stage 2에서도 L1 희소성 페널티($1,000/대)를 부과하여
    %   - lb = 0 이므로 알고리즘이 자율적으로 잉여 버스의 용량을 0으로 소멸 가능
    %   - 4대 유지 vs 2대로 줄이기 사이에서 2대가 피트니스 경쟁 우위
    %   - 최종 저장 시에는 pure_fval(순수 비용)로 환산하여 비교의 정확성 보장
    
    % 1x32 배열에 N개의 용량을 해당 인덱스에 매핑
    Q_kVAR = zeros(1, 32);
    Q_kVAR(selected_idx) = x_sizing;
    
    % 연속 실수를 50kVAR 단위 상용 규격 스텝으로 보정
    Q_kVAR_rounded = round(Q_kVAR / 50) * 50;
    
    % [B안 핵심] L1 희소성 페널티: 이미 objective_cost에 $678 고정비가 포함되어 있어 이중 부과 방지 위해 0으로 설정
    install_count = sum(Q_kVAR_rounded > 0);
    sparsity_penalty = 0;
    
    % 전압 제약 조건 검사
    try
        [c, ~] = nonlcon_voltage(Q_kVAR_rounded);
    catch
        cost = 1e8;
        return;
    end
    
    violations = max(0, c);
    total_violation = sum(violations);
    
    % 순수 비용 산출
    base_cost = objective_cost(Q_kVAR_rounded);
    
    if total_violation > 0
        % 전압 제약 위반: 압도적인 페널티 부과 (희소성보다 전압 만족이 우선)
        cost = base_cost + sparsity_penalty + 1e6 + total_violation * 1e7;
    else
        % 모든 제약 만족: 순수 비용 + 희소성 페널티 (단, 저장 시에는 순수 비용만 사용)
        cost = base_cost + sparsity_penalty;
    end
end
