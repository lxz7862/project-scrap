# 기계룡 v001 실증 결과

- 원본은 `full-imagegen.png`와 `parts-imagegen.png`다. 제작에 사용한 디자인 참조, 프롬프트와 규격을 작업 폴더에 보관했다.
- 조립 참고 이미지와 9개 파츠를 공식 Sprite Fusion Pixel Snapper 1.0.0으로 처리했다. 파츠에 8px 공통 그리드와 15색 공통 팔레트를 사용했다. 각 CLI 출력과 해시는 `official/` 및 `prepared.json`에 있다.
- 최종 PNG 9개를 `res://assets/variants/dragon/v001/`에 적용했다. 원본 ROOK 씬에서 상속하는 `res://tests/scenes/dragon_pilot.tscn`이 외형 Resource를 불러온다. 등부포는 이 실증에서 외형 슬롯이며 손 무장의 입력·장착 로직을 공유하지 않는다.
- macOS Godot 4.7.2에서 640×360 게임 화면 9장을 캡처했다. 대기, 걷기, 부스터, 양방향 펄스 발사, 현장 무장 교체, 블레이드 공격, 펄스 재장착을 확인했다.
- 이전 참조로 복구한 뒤 의도적으로 Godot 완료 표식을 누락시켰다. 실패 시 8개 Resource의 이전 해시를 확인하고, 정상 작업 설정으로 다시 적용했다. 검증 로그는 `logs/`에 있다.
