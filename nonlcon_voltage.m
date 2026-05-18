function [c, ceq] = nonlcon_voltage(Q_kVAR)
    % nonlcon_voltage - GA를 위한 전압 및 설치 대수 비선형 제약 조건
    % c <= 0 일 때만 제약을 만족하는 것으로 평가됨
    
    % 알고리즘의 연속 실수를 50kVAR 단위 규격 스텝으로 매핑
    Q_kVAR = round(Q_kVAR / 50) * 50;
    
    % 조류계산 수행
    try
        V_bus = run_load_flow(Q_kVAR);
    catch
        % 조류계산 실패 시 매우 큰 양수를 반환하여 폐기 유도
        c = ones(1, 67) * 1e6;
        ceq = [];
        return;
    end
    
    % 1. 전압 제약 (0.90 ~ 1.05 p.u.)
    % V >= 0.90 -> 0.90 - V <= 0
    % V <= 1.05 -> V - 1.05 <= 0
    c_volt_min = 0.90 - V_bus;
    c_volt_max = V_bus - 1.05;
    
    % 2. 설치 대수 제약 (최대 5대)
    % 개수 <= 5 -> 개수 - 5 <= 0
    install_count = sum(Q_kVAR > 0);
    c_count = install_count - 5;
    
    % 모든 부등식 제약을 1차원 벡터로 병합
    c = [c_volt_min, c_volt_max, c_count];
    
    % 등식 제약은 없음
    ceq = [];
end
