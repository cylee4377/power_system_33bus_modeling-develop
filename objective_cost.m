function cost = objective_cost(Q_kVAR)
    % objective_cost - 순수 커패시터 설치 비용 계산 함수
    % 제약 조건이나 조류 계산은 포함하지 않습니다. (단위: 달러)
    
    % 알고리즘의 연속 실수를 50kVAR 단위 규격 스텝으로 매핑
    Q_kVAR = round(Q_kVAR / 50) * 50;
    
    % 커패시터가 설치된(0 초과) 모선 인덱스
    installed_mask = (Q_kVAR > 0);
    
    % 설치 내역이 없으면 비용 0 반환
    if ~any(installed_mask)
        cost = 0;
        return;
    end
    
    % [수정] kVAR 수치 자체를 변수 D에 직접 대입 (var 단위 변환 제거)
    D = Q_kVAR(installed_mask);
    
    % 개별 비용 계산: C(D) = 0.000375 * D^2 - 0.304 * D + 678
    cost_array = 0.000375 * (D.^2) - 0.304 * D + 678;
    
    % 총 비용 합산
    cost = sum(cost_array);
end
